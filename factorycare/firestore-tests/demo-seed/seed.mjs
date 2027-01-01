// Seeds and verifies the demo data through the normal client SDK, so every write
// is checked by the deployed Security Rules. Each record is written by the
// account whose role does it in the app. Nothing is ever deleted, and an
// existing document is only moved forward along its own unfinished demo flow.
import { deleteApp, initializeApp } from 'firebase/app';
import { connectAuthEmulator, inMemoryPersistence, initializeAuth, signInWithEmailAndPassword } from 'firebase/auth';
import {
  collection, connectFirestoreEmulator, doc, documentId, endAt, getCountFromServer, getDocFromServer,
  getDocs, getFirestore, orderBy, query, runTransaction, serverTimestamp, setDoc, startAt, terminate,
  Timestamp, updateDoc, where, writeBatch,
} from 'firebase/firestore';
import * as data from './data.mjs';

const stamps = () => ({ createdAt: serverTimestamp(), updatedAt: serverTimestamp() });
const daysFromNow = (days, hour = 10) => {
  const d = new Date();
  d.setDate(d.getDate() + days);
  d.setHours(hour, 0, 0, 0);
  return Timestamp.fromDate(d);
};
const addDays = (ts, days) => {
  const d = ts.toDate();
  d.setDate(d.getDate() + days);
  return Timestamp.fromDate(d);
};

/// Signs in one account. `emulator` = { host, auth, firestore } for local runs.
export async function openSession(config, key, email, password, emulator) {
  const app = initializeApp(config, `demo-seed-${key}-${Date.now()}`);
  const auth = initializeAuth(app, { persistence: inMemoryPersistence });
  const db = getFirestore(app);
  if (emulator) {
    connectAuthEmulator(auth, `http://${emulator.host}:${emulator.auth}`, { disableWarnings: true });
    connectFirestoreEmulator(db, emulator.host, emulator.firestore);
  }
  const close = async () => { await terminate(db); await deleteApp(app); };
  try {
    const { user } = await signInWithEmailAndPassword(auth, email, password);
    return { key, uid: user.uid, auth, db, close };
  } catch (e) {
    await close();
    throw e;
  }
}

const SIGN_IN_PROBLEMS = {
  // Firebase does not tell a missing account from a wrong password.
  'auth/invalid-credential': 'hesap yok veya parola yanlış',
  'auth/user-not-found': 'hesap yok',
  'auth/wrong-password': 'parola yanlış',
  'auth/user-disabled': 'hesap Authentication içinde kapatılmış',
  'auth/invalid-email': 'e-posta adresi geçersiz',
};

/// Text for a problem of this one account, or null when the error is a general
/// one (network, API key, quota) that must stop the command.
export const signInProblem = (e) => SIGN_IN_PROBLEMS[e.code] ?? null;

/// Read-only: compares every required account with its expected role.
/// `failed` holds the sign-in problem of accounts without a session.
export async function accountReport(s, failed = {}) {
  const rows = [];
  const seen = new Set();
  for (const [key, role] of Object.entries(data.ACCOUNTS)) {
    const row = { hesap: key, beklenen: role, bulunan: '-', sorun: '' };
    rows.push(row);
    if (!s[key]) { row.sorun = failed[key] ?? 'oturum yok'; continue; }
    if (seen.has(s[key].uid)) { row.sorun = 'aynı hesap iki kez kullanılmış'; continue; }
    seen.add(s[key].uid);
    const u = (await getDocFromServer(doc(s[key].db, 'users', s[key].uid))).data();
    row.bulunan = u?.roleId ?? '-';
    if (!u) row.sorun = 'users profili yok (uygulamadan giriş yapıp tamamlayın)';
    else if (u.status !== 'active') row.sorun = 'hesap aktif değil';
    else if (u.roleId === 'admin') row.sorun = 'bu Admin hesabı; değiştirmeyin, başka bir e-posta kullanın';
    else if (u.roleId !== role) row.sorun = `rolü "${u.roleId}", beklenen "${role}" (Admin değiştirmeli)`;
  }
  return rows;
}

/// Refuses to continue unless every account is active and has the expected role.
/// Roles are never changed here: only an Admin does that, in the app.
export async function checkAccounts(s) {
  const problems = (await accountReport(s)).filter((r) => r.sorun).map((r) => `${r.hesap}: ${r.sorun}`);
  if (problems.length) throw new Error(`Hesaplar uygun değil:\n- ${problems.join('\n- ')}`);
}

/// A real record that already uses a demo code would become ambiguous: stop first.
async function checkCodes(db) {
  for (const col of ['factories', 'departments', 'production_lines', 'machine_categories', 'machines', 'warehouses', 'spare_parts']) {
    const snap = await getDocs(query(collection(db, col), where('code', '>=', 'DEMO-'), where('code', '<', 'DEMO-\uf8ff')));
    const taken = snap.docs.filter((d) => !d.id.startsWith(data.DEMO_PREFIX));
    if (taken.length) throw new Error(`${col}: "${taken[0].get('code')}" kodu demo dışı bir kayıtta kullanılıyor. Hiçbir şey yazılmadı.`);
  }
}

/// `onWrite(what)` is called after each committed write.
export async function seed(s, onWrite = () => {}) {
  await checkAccounts(s);
  const mgr = s.manager;
  await checkCodes(mgr.db);
  const result = { created: {}, skipped: {}, notes: [] };
  const count = (kind, col) => { result[kind][col] = (result[kind][col] ?? 0) + 1; };
  const read = async (col, id) => (await getDocFromServer(doc(mgr.db, col, id))).data();
  const done = (col, id) => { count('created', col); onWrite(`${col}/${id}`); };

  async function create(session, col, id, body) {
    if (await read(col, id)) { count('skipped', col); return; }
    await setDoc(doc(session.db, col, id), { ...body, ...stamps() });
    done(col, id);
  }

  for (const col of ['factories', 'departments', 'production_lines', 'machine_categories', 'warehouses']) {
    for (const [id, d] of Object.entries(data[col])) await create(mgr, col, id, { ...d, isActive: true });
  }
  for (const [id, d] of Object.entries(data.machines)) {
    await create(mgr, 'machines', id, { ...d, commissionedAt: Timestamp.fromDate(d.commissionedAt) });
  }
  for (const [id, d] of Object.entries(data.spare_parts)) {
    await create(mgr, 'spare_parts', id, { ...d, quantityOnHand: 0, isActive: true });
  }

  // Ledger entry and balance in one transaction, like the app.
  async function move(session, id, e) {
    if (await read('stock_movements', id)) { count('skipped', 'stock_movements'); return; }
    await runTransaction(session.db, async (tx) => {
      const partRef = doc(session.db, 'spare_parts', e.part);
      const part = (await tx.get(partRef)).data();
      const next = part.quantityOnHand + (e.type === 'in' || (e.type === 'adjustment' && !e.decrease) ? e.quantity : -e.quantity);
      if (next < 0) throw new Error(`Stok yetersiz: ${part.code} (mevcut ${part.quantityOnHand}, gereken ${e.quantity})`);
      tx.set(doc(session.db, 'stock_movements', id), {
        sparePartId: e.part, warehouseId: e.warehouse ?? part.warehouseId, type: e.type, quantity: e.quantity,
        performedById: session.uid, occurredAt: e.days === undefined ? serverTimestamp() : daysFromNow(-e.days, 9),
        balanceAfter: next, ...(e.workOrderId && { workOrderId: e.workOrderId }), ...(e.note && { note: e.note }), ...stamps(),
      });
      tx.update(partRef, { quantityOnHand: next, lastMovementId: id, updatedAt: serverTimestamp() });
    });
    done('stock_movements', id);
  }
  for (const [id, e] of Object.entries(data.stockEntries)) await move(mgr, id, e);

  for (const [id, plan] of Object.entries(data.maintenance_plans)) {
    const { history, status, ...body } = plan;
    const items = Object.entries(history);
    await create(mgr, 'maintenance_plans', id, {
      ...body, status: 'active', createdById: mgr.uid, nextDueAt: daysFromNow(-items[0][1].days),
    });
    for (const [i, [recId, h]] of items.entries()) {
      if (await read('maintenance_records', recId)) { count('skipped', 'maintenance_records'); continue; }
      if ((await read('maintenance_plans', id)).status !== 'active') {
        result.notes.push(`${recId}: plan artık aktif değil, geçmiş kaydı eklenmedi.`);
        continue;
      }
      const performedAt = daysFromNow(-h.days);
      const batch = writeBatch(mgr.db);
      batch.set(doc(mgr.db, 'maintenance_records', recId), {
        machineId: plan.machineId, machineCodeSnapshot: data.machines[plan.machineId].code, planId: id,
        performedById: mgr.uid, performedAt, summary: h.summary, durationMinutes: h.durationMinutes, ...stamps(),
      });
      batch.update(doc(mgr.db, 'maintenance_plans', id), {
        lastCompletedAt: performedAt, nextDueAt: addDays(performedAt, plan.intervalDays), updatedAt: serverTimestamp(),
        // Set together with the last record, so a plan resumed later stays resumed.
        ...(i === items.length - 1 && { status }),
      });
      await batch.commit();
      done('maintenance_records', recId);
    }
  }

  for (const [id, f] of Object.entries(data.fault_reports)) {
    const op = s[f.reporter];
    const mc = data.machines[f.machineId];
    await create(op, 'fault_reports', id, {
      machineId: f.machineId, reporterId: op.uid, title: f.title, description: f.description, priority: f.priority,
      status: 'open', machineCodeSnapshot: mc.code, machineNameSnapshot: mc.name, reportedAt: serverTimestamp(),
    });
  }

  // Moves a fault forward to `target`. A status that is not before the target
  // on this path was set by a user (or an earlier run) and is left alone.
  async function advanceFault(id, target) {
    const f = data.fault_reports[id];
    const path = target === 'cancelled' ? ['open', 'cancelled'] : ['open', 'triaged', 'in_progress', 'resolved', 'closed'];
    const end = path.indexOf(target);
    const cur = path.indexOf((await read('fault_reports', id)).status);
    if (cur < 0) return;
    for (let i = cur + 1; i <= end; i++) {
      await updateDoc(doc(mgr.db, 'fault_reports', id), {
        status: path[i], updatedAt: serverTimestamp(),
        ...(path[i] === 'resolved' && { resolutionSummary: f.resolutionSummary }),
        ...(path[i] === 'closed' && { closedAt: serverTimestamp() }),
      });
      onWrite(`fault_reports/${id} -> ${path[i]}`);
    }
  }
  const isFinished = (st) => st === 'resolved' || st === 'closed';
  for (const [id, f] of Object.entries(data.fault_reports)) await advanceFault(id, isFinished(f.status) ? 'in_progress' : f.status);

  for (const [id, w] of Object.entries(data.work_orders)) {
    await create(mgr, 'work_orders', id, {
      title: w.title, machineId: w.machineId, machineCodeSnapshot: data.machines[w.machineId].code, createdById: mgr.uid,
      priority: w.priority, status: w.tech ? 'assigned' : 'open', dueAt: daysFromNow(w.dueDays, 17),
      description: w.description ?? data.fault_reports[w.fault].description,
      ...(w.fault && { sourceFaultReportId: w.fault }), ...(w.tech && { assignedTechnicianId: s[w.tech].uid }),
    });
    if (!['in_progress', 'completed'].includes(w.status)) continue;
    const tech = s[w.tech];
    let now = await read('work_orders', id);
    if (now.assignedTechnicianId !== tech.uid || now.status === 'cancelled') {
      result.notes.push(`${id}: kullanıcı tarafından değiştirilmiş, olduğu gibi bırakıldı.`);
      continue;
    }
    const ref = doc(tech.db, 'work_orders', id);
    if (now.status === 'assigned') {
      await updateDoc(ref, { status: 'in_progress', startedAt: serverTimestamp(), updatedAt: serverTimestamp() });
      onWrite(`work_orders/${id} -> in_progress`);
    }
    for (const [mvId, [part, quantity, warehouse]] of Object.entries(w.used ?? {})) {
      await move(tech, mvId, { part, quantity, warehouse, type: 'out', workOrderId: id, note: w.title });
    }
    if (w.status !== 'completed') continue;
    now = await read('work_orders', id);
    if (now.status === 'in_progress') {
      await updateDoc(ref, { status: 'completed', completedAt: serverTimestamp(), completionSummary: w.summary, updatedAt: serverTimestamp() });
      onWrite(`work_orders/${id} -> completed`);
    }
    await create(tech, 'maintenance_records', `wo_${id}`, {
      machineId: w.machineId, machineCodeSnapshot: data.machines[w.machineId].code, workOrderId: id, performedById: tech.uid,
      performedAt: serverTimestamp(), summary: w.summary, durationMinutes: w.minutes,
      usedPartIds: Object.values(w.used ?? {}).map(([part]) => part),
    });
  }
  for (const [id, f] of Object.entries(data.fault_reports)) if (isFinished(f.status)) await advanceFault(id, f.status);
  return result;
}

/// Reads everything back with the role accounts and checks it. Returns
/// { counts, dashboards, problems }; statuses may differ after a live demo.
export async function verify(s) {
  await checkAccounts(s);
  const { db } = s.manager;
  const problems = [];
  const must = (ok, text) => { if (!ok) problems.push(text); };
  const byId = {};
  const counts = {};
  for (const col of Object.keys(data.EXPECTED)) {
    byId[col] = new Map();
    for (const prefix of col === 'maintenance_records' ? ['demo_', 'wo_demo_'] : ['demo_']) {
      const snap = await getDocs(query(collection(db, col), orderBy(documentId()), startAt(prefix), endAt(`${prefix}\uf8ff`)));
      for (const d of snap.docs) byId[col].set(d.id, d.data());
    }
    counts[col] = byId[col].size;
    must(counts[col] >= data.EXPECTED[col], `${col}: ${counts[col]} kayıt, beklenen ${data.EXPECTED[col]}`);
  }

  const uids = Object.fromEntries(Object.entries(s).map(([k, v]) => [v.uid, data.ACCOUNTS[k]]));
  const refs = {
    departments: { factoryId: 'factories' },
    production_lines: { factoryId: 'factories', departmentId: 'departments' },
    machines: { productionLineId: 'production_lines', categoryId: 'machine_categories' },
    warehouses: { factoryId: 'factories' },
    spare_parts: { warehouseId: 'warehouses', lastMovementId: 'stock_movements' },
    stock_movements: { sparePartId: 'spare_parts', warehouseId: 'warehouses', workOrderId: 'work_orders' },
    maintenance_plans: { machineId: 'machines' },
    maintenance_records: { machineId: 'machines', planId: 'maintenance_plans', workOrderId: 'work_orders' },
    fault_reports: { machineId: 'machines' },
    work_orders: { machineId: 'machines', sourceFaultReportId: 'fault_reports' },
  };
  for (const [col, fields] of Object.entries(refs)) {
    for (const [id, d] of byId[col]) {
      for (const [field, target] of Object.entries(fields)) {
        if (d[field] == null || byId[target].has(d[field])) continue;
        // e.g. a movement a user added later has an automatic id
        must((await getDocFromServer(doc(db, target, d[field]))).exists(), `${col}/${id}.${field} geçersiz: ${d[field]}`);
      }
    }
  }
  for (const [id, d] of byId.fault_reports) must(uids[d.reporterId] === 'operator', `fault_reports/${id}: bildiren demo operatörü değil`);
  for (const [id, d] of byId.work_orders) {
    must(d.assignedTechnicianId == null || uids[d.assignedTechnicianId] === 'technician', `work_orders/${id}: atanan kişi demo teknisyeni değil`);
    const f = byId.fault_reports.get(d.sourceFaultReportId);
    must(!f || f.machineId === d.machineId, `work_orders/${id}: makine arızadakiyle aynı değil`);
  }

  // Balance = every ledger entry of the part in order, including later ones.
  for (const [id, part] of byId.spare_parts) {
    const snap = await getDocs(query(collection(db, 'stock_movements'), where('sparePartId', '==', id)));
    const moves = snap.docs.map((d) => d.data()).sort((a, b) => a.createdAt.toMillis() - b.createdAt.toMillis());
    let balance = 0;
    for (const mv of moves) {
      const options = mv.type === 'in' ? [balance + mv.quantity] : mv.type === 'out' ? [balance - mv.quantity] : [balance + mv.quantity, balance - mv.quantity];
      must(options.includes(mv.balanceAfter), `${part.code}: hareket sonrası bakiye hatalı (${mv.balanceAfter})`);
      balance = mv.balanceAfter;
    }
    must(balance === part.quantityOnHand, `${part.code}: bakiye ${part.quantityOnHand}, hareketlerin sonucu ${balance}`);
  }

  // Same count queries as lib/features/dashboard/data/dashboard_queries.dart.
  const n = async (session, col, ...filters) => (await getCountFromServer(query(collection(session.db, col), ...filters))).data().count;
  const denied = async (session, col) => n(session, col).then(() => false, (e) => e.code === 'permission-denied');
  const active = where('status', 'in', ['open', 'triaged', 'in_progress']);
  const critical = where('priority', '==', 'critical');
  const recent = where('performedAt', '>=', Timestamp.fromMillis(Date.now() - 30 * 864e5));
  const due = [where('status', '==', 'active'), where('nextDueAt', '<=', Timestamp.now())];
  const dashboards = {};
  for (const [key, session] of Object.entries(s)) {
    const own = (field) => where(field, '==', session.uid);
    const role = data.ACCOUNTS[key];
    const card = (dashboards[key] = { makine: await n(session, 'machines') });
    if (role !== 'technician') {
      const mine = role === 'operator' ? [own('reporterId')] : [];
      card.acikAriza = await n(session, 'fault_reports', ...mine, active);
      card.kritikAriza = await n(session, 'fault_reports', ...mine, critical, active);
    }
    if (role === 'operator') {
      must(await denied(session, 'fault_reports'), `${key}: başkalarının arızalarını okuyabiliyor`);
      must(await denied(session, 'work_orders'), `${key}: iş emirlerini listeleyebiliyor`);
      must(await denied(session, 'spare_parts'), `${key}: stoku okuyabiliyor`);
      continue;
    }
    const mine = role === 'technician' ? own('assignedTechnicianId') : null;
    card.acikIsEmri = await n(session, 'work_orders', ...(mine ? [mine, where('status', 'in', ['assigned', 'in_progress'])] : [active2()]));
    card.bekleyenPlan = await n(session, 'maintenance_plans', ...due);
    card.tamamlananBakim = await n(session, 'maintenance_records', ...(mine ? [own('performedById')] : []), recent);
    if (mine) {
      const list = await getDocs(query(collection(session.db, 'work_orders'), mine));
      const expected = [...byId.work_orders].filter(([, d]) => d.assignedTechnicianId === session.uid).map(([id]) => id);
      must(expected.length > 0 && expected.every((id) => list.docs.some((d) => d.id === id)), `${key}: atanan iş emirlerini göremiyor`);
      must(await denied(session, 'work_orders'), `${key}: bütün iş emirlerini okuyabiliyor`);
      must(await denied(session, 'fault_reports'), `${key}: arızaları okuyabiliyor`);
    }
  }
  return { counts, dashboards, problems };

  function active2() { return where('status', 'in', ['open', 'assigned', 'in_progress']); }
}
