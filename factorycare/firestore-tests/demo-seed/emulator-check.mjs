// Tests the demo seeding against the LOCAL Auth/Firestore emulators only:
//   firebase emulators:exec --only auth,firestore --project demo-factorycare "node --test firestore-tests/demo-seed/emulator-check.mjs"
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { deleteApp, initializeApp } from 'firebase/app';
import { connectAuthEmulator, createUserWithEmailAndPassword, getAuth } from 'firebase/auth';
import { connectFirestoreEmulator, doc, getFirestore, serverTimestamp, setDoc, updateDoc } from 'firebase/firestore';
import { ACCOUNTS, EXPECTED } from './data.mjs';
import { accountReport, openSession, seed, signInProblem, verify } from './seed.mjs';

const PROJECT = 'demo-factorycare';
const emulator = { host: '127.0.0.1', auth: 9099, firestore: 8085 };
const config = { projectId: PROJECT, apiKey: 'demo' };
const password = 'test-only-123';
const email = (key) => `${key.toLowerCase()}@demo-seed.example.com`;
const docsUrl = `http://${emulator.host}:${emulator.firestore}/v1/projects/${PROJECT}/databases/(default)/documents`;
const owner = { Authorization: 'Bearer owner', 'Content-Type': 'application/json' };

/// Registers like the app (Operator, checked by the Rules); the role is then set
/// the way the owner does it in the Console, with the emulator's owner token.
async function register(key, role) {
  const app = initializeApp(config, `register-${key}`);
  const auth = getAuth(app);
  connectAuthEmulator(auth, `http://${emulator.host}:${emulator.auth}`, { disableWarnings: true });
  const db = getFirestore(app);
  connectFirestoreEmulator(db, emulator.host, emulator.firestore);
  const { user } = await createUserWithEmailAndPassword(auth, email(key), password);
  const names = { manager: 'Ayşe Yıldız', technician1: 'Çağrı Işık', technician2: 'Şükrü Öztürk', technician3: 'Gülşen İnce', operator1: 'Oğuz Kılıç', operator2: 'İpek Şahin', operator3: 'Ümit Doğan', admin: 'Gerçek Yönetici' };
  await setDoc(doc(db, 'users', user.uid), {
    displayName: names[key], email: email(key), roleId: 'operator', status: 'active', createdAt: serverTimestamp(), updatedAt: serverTimestamp(),
  });
  if (role !== 'operator') {
    const res = await fetch(`${docsUrl}/users/${user.uid}?updateMask.fieldPaths=roleId`, { method: 'PATCH', headers: owner, body: JSON.stringify({ fields: { roleId: { stringValue: role } } }) });
    assert.equal(res.status, 200);
  }
  await deleteApp(app);
}

async function snapshot() {
  const all = {};
  for (const col of [...Object.keys(EXPECTED), 'users', 'roles', 'permissions']) {
    const res = await fetch(`${docsUrl}/${col}?pageSize=300`, { headers: owner });
    for (const d of (await res.json()).documents ?? []) all[d.name.split('/documents/')[1]] = JSON.stringify(d.fields);
  }
  return all;
}

test('AC-15.1, AC-15.2, AC-15.3, AC-15.4 demo seeding is complete, repeatable and leaves other data alone', async (t) => {
  const s = {};
  t.after(async () => { for (const x of Object.values(s)) await x.close(); });
  await register('admin', 'admin');
  for (const [key, role] of Object.entries(ACCOUNTS)) {
    // technician3 starts with the wrong role: seeding must refuse to run.
    await register(key, key === 'technician3' ? 'operator' : role);
    s[key] = await openSession(config, key, email(key), password, emulator);
  }
  const mgr = s.manager.db;
  await setDoc(doc(mgr, 'machine_categories/gercek'), { name: 'Gerçek kategori', code: 'GERCEK', isActive: true, createdAt: serverTimestamp(), updatedAt: serverTimestamp() });
  const before = await snapshot();

  // The account check names every problem and writes nothing.
  const failed = {};
  for (const [key, mail, pass] of [['operator1', 'yok@demo-seed.example.com', password], ['operator2', email('operator2'), 'yanlis-parola']]) {
    await assert.rejects(openSession(config, `x-${key}`, mail, pass, emulator), (e) => { failed[key] = signInProblem(e); return true; });
  }
  assert.equal(signInProblem({ code: 'auth/network-request-failed' }), null);
  const adminSession = await openSession(config, 'admin', email('admin'), password, emulator);
  const { operator1, operator2, ...rest } = s;
  const report = await accountReport({ ...rest, technician1: adminSession, technician2: s.manager }, failed);
  await adminSession.close();
  const problem = Object.fromEntries(report.map((r) => [r.hesap, r.sorun]));
  assert.match(problem.operator1, /hesap yok/);
  assert.match(problem.operator2, /parola yanlış/);
  assert.match(problem.technician1, /Admin hesabı/);
  assert.match(problem.technician2, /iki kez/);
  assert.match(problem.technician3, /rolü "operator"/);
  assert.deepEqual([problem.manager, problem.operator3], ['', '']);
  assert.deepEqual(await snapshot(), before);

  await assert.rejects(seed(s), /technician3: rolü "operator"/);
  assert.deepEqual(await snapshot(), before, 'nothing is written with wrong roles');
  await fetch(`${docsUrl}/users/${s.technician3.uid}?updateMask.fieldPaths=roleId`, { method: 'PATCH', headers: owner, body: JSON.stringify({ fields: { roleId: { stringValue: 'technician' } } }) });
  const real = await snapshot();

  // Interrupted at several points, then finished by later runs.
  for (const stop of [20, 45, 30, 12]) {
    let n = 0;
    await assert.rejects(seed(s, () => { if (++n === stop) throw new Error('interrupted'); }), /interrupted/);
  }
  await seed(s);
  const seeded = await snapshot();
  const v = await verify(s);
  assert.deepEqual(v.problems, []);
  assert.deepEqual(v.counts, EXPECTED);
  assert.deepEqual(v.dashboards.manager, { makine: 14, acikAriza: 6, kritikAriza: 2, acikIsEmri: 4, bekleyenPlan: 1, tamamlananBakim: 5 });
  assert.deepEqual(v.dashboards.technician2, { makine: 14, acikIsEmri: 1, bekleyenPlan: 1, tamamlananBakim: 1 });
  assert.deepEqual(v.dashboards.operator3, { makine: 14, acikAriza: 3, kritikAriza: 1 });
  for (const [path, fields] of Object.entries(real)) assert.equal(seeded[path], fields, `${path} must not change`);
  assert.ok(Object.keys(seeded).every((p) => real[p] || /\/(wo_)?demo_/.test(p)), 'every new record is marked as demo');
  const status = (path) => JSON.parse(seeded[path]).status.stringValue;
  assert.deepEqual(
    ['ring_titresim', 'tarak_toz', 'cer_mukerrer', 'dokuma_atki', 'dokuma_fren', 'ram_sicaklik'].map((x) => status(`fault_reports/demo_flt_${x}`)),
    ['in_progress', 'closed', 'cancelled', 'triaged', 'resolved', 'open'],
  );

  // Leaves the seeded data for integration_test/demo_data_test.dart.
  if (process.env.DEMO_KEEP) return;

  // A second run writes nothing, and changes made during a demo are kept.
  const again = await seed(s);
  assert.deepEqual(again.created, {});
  assert.deepEqual(await snapshot(), seeded);
  const now = { updatedAt: serverTimestamp() };
  await updateDoc(doc(mgr, 'fault_reports/demo_flt_ram_sicaklik'), { status: 'triaged', ...now });
  await updateDoc(doc(mgr, 'maintenance_plans/demo_plan_kazan'), { status: 'active', ...now });
  await updateDoc(doc(mgr, 'work_orders/demo_wo_dokuma_atki'), { status: 'cancelled', ...now });
  await updateDoc(doc(mgr, 'machines/demo_mc_jet'), { status: 'operational', ...now });
  const used = await snapshot();
  assert.deepEqual((await seed(s)).created, {});
  assert.deepEqual(await snapshot(), used);
  assert.deepEqual((await verify(s)).problems, []);
});
