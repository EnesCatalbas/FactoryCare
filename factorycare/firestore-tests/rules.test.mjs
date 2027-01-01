import { test, before, after, beforeEach } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} from '@firebase/rules-unit-testing';
import {
  doc, getDoc, setDoc, addDoc, updateDoc, deleteDoc, collection, getDocs,
  query, where, serverTimestamp, Timestamp, deleteField, getCountFromServer, orderBy, limit, writeBatch, Bytes,
} from 'firebase/firestore';

let env;
const ts = () => serverTimestamp();
const clean = (o) => Object.fromEntries(Object.entries(o).filter(([, v]) => v !== undefined));

const userDoc = (roleId, extra = {}) => ({
  displayName: 'Test', email: 'x@example.com', roleId, status: 'active',
  createdAt: Timestamp.now(), updatedAt: Timestamp.now(), ...extra,
});

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-factorycare',
    firestore: { rules: readFileSync('../firestore.rules', 'utf8') },
  });
});
after(async () => { await env.cleanup(); });

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'users/admin1'), userDoc('admin', { email: 'admin@example.com' }));
    await setDoc(doc(db, 'users/mgr1'), userDoc('maintenance_manager'));
    await setDoc(doc(db, 'users/tech1'), userDoc('technician'));
    await setDoc(doc(db, 'users/tech2'), userDoc('technician'));
    await setDoc(doc(db, 'users/op1'), userDoc('operator'));
    await setDoc(doc(db, 'users/op2'), userDoc('operator'));
    await setDoc(doc(db, 'users/off1'), userDoc('operator', { status: 'inactive' }));
    await setDoc(doc(db, 'factories/f1'), { name: 'F', code: 'F1', isActive: true, createdAt: Timestamp.now(), updatedAt: Timestamp.now() });
    await setDoc(doc(db, 'production_lines/l1'), { name: 'L', code: 'L1', factoryId: 'f1', isActive: true, createdAt: Timestamp.now(), updatedAt: Timestamp.now() });
    await setDoc(doc(db, 'machine_categories/c1'), { name: 'C', code: 'C1', isActive: true, createdAt: Timestamp.now(), updatedAt: Timestamp.now() });
    await setDoc(doc(db, 'machines/m1'), { name: 'M', code: 'M1', productionLineId: 'l1', categoryId: 'c1', status: 'operational', createdAt: Timestamp.now(), updatedAt: Timestamp.now() });
    await setDoc(doc(db, 'fault_reports/fr1'), { machineId: 'm1', reporterId: 'op1', title: 'T', description: 'D', priority: 'normal', status: 'open', reportedAt: Timestamp.now(), createdAt: Timestamp.now(), updatedAt: Timestamp.now() });
    await setDoc(doc(db, 'work_orders/wo1'), { title: 'W', machineId: 'm1', sourceFaultReportId: 'fr1', assignedTechnicianId: 'tech1', createdById: 'mgr1', priority: 'normal', status: 'assigned', createdAt: Timestamp.now(), updatedAt: Timestamp.now() });
    await setDoc(doc(db, 'spare_parts/p1'), { name: 'P', code: 'P1', unit: 'adet', quantityOnHand: 5, reorderLevel: 1, isActive: true, createdAt: Timestamp.now(), updatedAt: Timestamp.now() });
    await setDoc(doc(db, 'warehouses/w1'), { name: 'W', code: 'W1', isActive: true, createdAt: Timestamp.now(), updatedAt: Timestamp.now() });
  });
});

const as = (uid, email) => env.authenticatedContext(uid, email ? { email } : { email: `${uid}@example.com` }).firestore();
const anon = () => env.unauthenticatedContext().firestore();

// ------------------------------------------------------------ deny by default
test('AC-2.2 unauthenticated users cannot read or write anything', async () => {
  const db = anon();
  await assertFails(getDoc(doc(db, 'machines/m1')));
  await assertFails(getDoc(doc(db, 'users/op1')));
  await assertFails(setDoc(doc(db, 'machines/x'), { a: 1 }));
});

test('AC-2.2 authenticated user without a profile is denied; unknown collections and storage-like paths are denied', async () => {
  const db = as('ghost');
  await assertFails(getDoc(doc(db, 'machines/m1')));
  const admin = as('admin1');
  await assertFails(setDoc(doc(admin, 'extra_collection/x'), { a: 1 }));
  await assertFails(getDoc(doc(admin, 'users/op1/sub/x')));
});

test('inactive users are denied', async () => {
  await assertFails(getDoc(doc(as('off1'), 'machines/m1')));
});

// ------------------------------------------------------------ registration
test('AC-2.3 public registration creates only an active Operator with own UID', async () => {
  const db = as('new1', 'new1@example.com');
  const base = { displayName: 'New', email: 'new1@example.com', roleId: 'operator', status: 'active', createdAt: ts(), updatedAt: ts() };
  await assertSucceeds(setDoc(doc(db, 'users/new1'), base));
});

test('AC-2.3 registration rejects privileged roles, foreign UID, extra fields, wrong email, non-active', async () => {
  const db = as('new2', 'new2@example.com');
  const base = { displayName: 'New', email: 'new2@example.com', roleId: 'operator', status: 'active', createdAt: ts(), updatedAt: ts() };
  for (const roleId of ['admin', 'maintenance_manager', 'technician', 'root']) {
    await assertFails(setDoc(doc(db, 'users/new2'), { ...base, roleId }));
  }
  await assertFails(setDoc(doc(db, 'users/someone_else'), base));
  await assertFails(setDoc(doc(db, 'users/new2'), { ...base, isAdmin: true }));
  await assertFails(setDoc(doc(db, 'users/new2'), { ...base, email: 'other@example.com' }));
  await assertFails(setDoc(doc(db, 'users/new2'), { ...base, status: 'inactive' }));
  await assertFails(setDoc(doc(db, 'users/new2'), { ...base, factoryId: 'f1' }));
});

// ------------------------------------------------------------ users
test('AC-3.5 users cannot change their own role, status, department or factory', async () => {
  const db = as('op1');
  await assertSucceeds(updateDoc(doc(db, 'users/op1'), { displayName: 'Renamed', updatedAt: ts() }));
  await assertFails(updateDoc(doc(db, 'users/op1'), { roleId: 'admin', updatedAt: ts() }));
  await assertFails(updateDoc(doc(db, 'users/op1'), { status: 'active', departmentId: 'd', updatedAt: ts() }));
  await assertFails(updateDoc(doc(db, 'users/op1'), { factoryId: 'f1', updatedAt: ts() }));
});

test('AC-11.3 manager cannot change roles; admin can change others but not own role', async () => {
  await assertFails(updateDoc(doc(as('mgr1'), 'users/op1'), { roleId: 'technician', updatedAt: ts() }));
  await assertFails(updateDoc(doc(as('mgr1'), 'users/mgr1'), { roleId: 'admin', updatedAt: ts() }));
  await assertSucceeds(updateDoc(doc(as('admin1'), 'users/op1'), { roleId: 'technician', updatedAt: ts() }));
  await assertSucceeds(updateDoc(doc(as('admin1'), 'users/op2'), { status: 'inactive', updatedAt: ts() }));
  await assertFails(updateDoc(doc(as('admin1'), 'users/admin1'), { roleId: 'operator', updatedAt: ts() }));
  await assertFails(updateDoc(doc(as('admin1'), 'users/op1'), { roleId: 'superuser', updatedAt: ts() }));
});

test('profile read scopes', async () => {
  await assertSucceeds(getDoc(doc(as('op1'), 'users/op1')));
  await assertFails(getDoc(doc(as('op1'), 'users/op2')));
  await assertSucceeds(getDoc(doc(as('mgr1'), 'users/tech1')));
  await assertFails(getDoc(doc(as('mgr1'), 'users/op1')));
  await assertSucceeds(getDoc(doc(as('admin1'), 'users/op1')));
  await assertFails(getDocs(collection(as('op1'), 'users')));
  await assertFails(deleteDoc(doc(as('admin1'), 'users/op1')));
});

test('P03 app write shapes: registration, profile update and field clearing', async () => {
  // Exactly what operatorProfileData() sends (lower-cased email, server timestamps).
  const db = as('reg1', 'reg1@example.com');
  await assertSucceeds(setDoc(doc(db, 'users/reg1'), {
    displayName: 'Veli Demir', email: 'reg1@example.com', roleId: 'operator',
    status: 'active', createdAt: ts(), updatedAt: ts(),
  }));
  // Exactly what profileUpdateData() sends, including cleared optional fields.
  await assertSucceeds(updateDoc(doc(db, 'users/reg1'), {
    displayName: 'Veli D.', phone: '0532 111 22 33', jobTitle: deleteField(), updatedAt: ts(),
  }));
  await assertSucceeds(updateDoc(doc(db, 'users/reg1'), {
    displayName: 'Veli D.', phone: deleteField(), jobTitle: deleteField(), updatedAt: ts(),
  }));
  // Mixed-case email at registration is rejected only if it differs after lower-casing.
  await assertFails(setDoc(doc(as('reg2', 'reg2@example.com'), 'users/reg2'), {
    displayName: 'X', email: 'someone-else@example.com', roleId: 'operator',
    status: 'active', createdAt: ts(), updatedAt: ts(),
  }));
  // A user cannot edit another user's profile, nor create a profile for another UID.
  await assertFails(updateDoc(doc(as('reg1', 'reg1@example.com'), 'users/op1'), { displayName: 'Hacked', updatedAt: ts() }));
  await assertFails(setDoc(doc(as('reg1', 'reg1@example.com'), 'users/reg9'), {
    displayName: 'X', email: 'reg1@example.com', roleId: 'operator',
    status: 'active', createdAt: ts(), updatedAt: ts(),
  }));
});

// ------------------------------------------------------------ P05 dashboard counts
test('AC-5.2 P05 dashboard count queries: scoped queries pass, unscoped ones are denied', async () => {
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'maintenance_plans/mp1'), { name: 'P', machineId: 'm1', intervalDays: 30, nextDueAt: Timestamp.fromMillis(Date.now() - 1000), status: 'active', createdById: 'mgr1', createdAt: Timestamp.now(), updatedAt: Timestamp.now() });
    await setDoc(doc(db, 'maintenance_records/mr1'), { machineId: 'm1', performedById: 'tech1', workOrderId: 'wo1', performedAt: Timestamp.now(), summary: 'ok', createdAt: Timestamp.now(), updatedAt: Timestamp.now() });
  });
  const active = ['open', 'triaged', 'in_progress'];
  const since = Timestamp.fromMillis(Date.now() - 30 * 86400000);
  const nowTs = Timestamp.now();
  const count = (db, col, ...c) => getCountFromServer(query(collection(db, col), ...c));

  // The exact query shapes built by metricQueryFor() for each role.
  for (const uid of ['admin1', 'mgr1']) {
    const db = as(uid);
    await assertSucceeds(count(db, 'machines'));
    await assertSucceeds(count(db, 'fault_reports', where('status', 'in', active)));
    await assertSucceeds(count(db, 'fault_reports', where('priority', '==', 'critical'), where('status', 'in', active)));
    await assertSucceeds(count(db, 'work_orders', where('status', 'in', ['open', 'assigned', 'in_progress'])));
    await assertSucceeds(count(db, 'maintenance_plans', where('status', '==', 'active'), where('nextDueAt', '<=', nowTs)));
    await assertSucceeds(count(db, 'maintenance_records', where('performedAt', '>=', since)));
  }

  const op = as('op1');
  await assertSucceeds(count(op, 'machines'));
  const own = await assertSucceeds(count(op, 'fault_reports', where('reporterId', '==', 'op1'), where('status', 'in', active)));
  assert.equal(own.data().count, 1);
  await assertSucceeds(count(op, 'fault_reports', where('reporterId', '==', 'op1'), where('priority', '==', 'critical'), where('status', 'in', active)));
  // Never count everything and hide it in the UI:
  await assertFails(count(op, 'fault_reports', where('status', 'in', active)));
  await assertFails(count(op, 'work_orders', where('status', 'in', ['open', 'assigned'])));
  await assertFails(count(op, 'maintenance_plans', where('status', '==', 'active')));
  await assertFails(count(op, 'maintenance_records', where('performedAt', '>=', since)));

  const tech = as('tech1');
  await assertSucceeds(count(tech, 'machines'));
  const mine = await assertSucceeds(count(tech, 'work_orders', where('assignedTechnicianId', '==', 'tech1'), where('status', 'in', ['assigned', 'in_progress'])));
  assert.equal(mine.data().count, 1);
  await assertSucceeds(count(tech, 'maintenance_plans', where('status', '==', 'active'), where('nextDueAt', '<=', nowTs)));
  await assertSucceeds(count(tech, 'maintenance_records', where('performedById', '==', 'tech1'), where('performedAt', '>=', since)));
  await assertFails(count(tech, 'work_orders', where('status', 'in', ['open', 'assigned', 'in_progress'])));
  await assertFails(count(tech, 'work_orders', where('assignedTechnicianId', '==', 'tech2'), where('status', 'in', ['assigned'])));
  await assertFails(count(tech, 'maintenance_records', where('performedAt', '>=', since)));
  await assertFails(count(tech, 'fault_reports', where('status', 'in', active)));

  await assertFails(count(anon(), 'machines'));
  await assertFails(count(as('off1'), 'machines')); // disabled profile
});

// ------------------------------------------------------------ reference data
test('AC-6.3 machines: all active users read, only Admin/Manager write', async () => {
  await assertSucceeds(getDoc(doc(as('op1'), 'machines/m1')));
  await assertSucceeds(getDoc(doc(as('tech1'), 'machines/m1')));
  const m = { name: 'New', code: 'M2', productionLineId: 'l1', categoryId: 'c1', status: 'operational', createdAt: ts(), updatedAt: ts() };
  await assertFails(setDoc(doc(as('op1'), 'machines/m2'), m));
  await assertFails(setDoc(doc(as('tech1'), 'machines/m2'), m));
  await assertSucceeds(setDoc(doc(as('mgr1'), 'machines/m2'), m));
  await assertFails(setDoc(doc(as('admin1'), 'machines/m3'), { ...m, productionLineId: 'missing' }));
  await assertFails(deleteDoc(doc(as('admin1'), 'machines/m1')));
});

test('AC-6.4 machines: status enum, optional fields and deactivation (P06)', async () => {
  const mgr = as('mgr1');
  const m = { name: 'Press', code: 'PRS-1', productionLineId: 'l1', categoryId: 'c1', status: 'operational', createdAt: ts(), updatedAt: ts() };
  await assertFails(setDoc(doc(mgr, 'machines/s1'), { ...m, status: 'running' }));       // not in enum
  await assertFails(setDoc(doc(mgr, 'machines/s2'), { ...m, name: '' }));                // empty name
  await assertFails(setDoc(doc(mgr, 'machines/s3'), { ...m, categoryId: 'missing' }));   // missing category
  await assertFails(setDoc(doc(mgr, 'machines/s4'), { ...m, photoUrl: 'x' }));           // no file/image fields
  for (const status of ['operational', 'under_maintenance', 'out_of_service', 'inactive']) {
    await assertSucceeds(setDoc(doc(mgr, `machines/ok-${status}`), { ...m, status }));
  }
  await assertSucceeds(setDoc(doc(mgr, 'machines/full'), { ...m, manufacturer: 'ACME', model: 'X', serialNumber: '1', notes: 'n', commissionedAt: Timestamp.now() }));
  // Deactivate (update status only) by manager; operator/technician cannot.
  await assertSucceeds(updateDoc(doc(mgr, 'machines/m1'), { status: 'inactive', updatedAt: ts() }));
  await assertFails(updateDoc(doc(as('op1'), 'machines/m1'), { status: 'inactive', updatedAt: ts() }));
  await assertFails(updateDoc(doc(as('tech1'), 'machines/m1'), { status: 'inactive', updatedAt: ts() }));
  await assertFails(updateDoc(doc(mgr, 'machines/m1'), { status: 'bogus', updatedAt: ts() }));
});

test('reference data: staff create, others denied, line needs an existing factory (P06)', async () => {
  const base = { name: 'X', code: 'X1', isActive: true, createdAt: ts(), updatedAt: ts() };
  await assertSucceeds(setDoc(doc(as('admin1'), 'factories/f2'), base));
  await assertSucceeds(setDoc(doc(as('mgr1'), 'machine_categories/c2'), base));
  await assertFails(setDoc(doc(as('op1'), 'factories/f3'), base));
  await assertFails(setDoc(doc(as('tech1'), 'machine_categories/c3'), base));
  await assertSucceeds(setDoc(doc(as('mgr1'), 'production_lines/l2'), { ...base, factoryId: 'f1' }));
  await assertFails(setDoc(doc(as('mgr1'), 'production_lines/l3'), { ...base, factoryId: 'nope' }));
  await assertFails(deleteDoc(doc(as('admin1'), 'factories/f1')));
  await assertSucceeds(getDoc(doc(as('op1'), 'production_lines/l1')));
});

const definitions = ['factories/f1', 'departments/d1', 'production_lines/l1', 'machine_categories/c1', 'warehouses/w1'];
const seedDefinition = (path, data) => env.withSecurityRulesDisabled((c) => setDoc(doc(c.firestore(), path), data, { merge: true }));
const definition = (over = {}) => ({ name: 'X', code: 'X1', isActive: true, createdAt: Timestamp.now(), updatedAt: Timestamp.now(), ...over });

test('AC-6.7 definitions: only an Admin deletes one, and only after deactivation (FR-MACHINE-002)', async () => {
  await seedDefinition('departments/d1', definition());
  for (const path of definitions) {
    await assertFails(deleteDoc(doc(as('admin1'), path)));                                         // still active
    await assertSucceeds(updateDoc(doc(as('mgr1'), path), { isActive: false, updatedAt: ts() }));
    for (const uid of ['mgr1', 'tech1', 'op1', 'off1']) await assertFails(deleteDoc(doc(as(uid), path)));
    await assertFails(deleteDoc(doc(anon(), path)));
  }
  for (const path of definitions) await assertSucceeds(deleteDoc(doc(as('admin1'), path)));
});

test('AC-6.7 definitions: staff edit them; technicians and operators cannot (FR-MACHINE-002)', async () => {
  await seedDefinition('departments/d1', definition());
  for (const path of definitions) {
    await assertSucceeds(updateDoc(doc(as('mgr1'), path), { name: 'Yeni ad', code: 'YENI', updatedAt: ts() }));
    await assertFails(updateDoc(doc(as('mgr1'), path), { name: '', updatedAt: ts() }));
    await assertFails(updateDoc(doc(as('tech1'), path), { name: 'Y', updatedAt: ts() }));
    await assertFails(updateDoc(doc(as('op1'), path), { name: 'Y', updatedAt: ts() }));
  }
});

test('AC-6.7 definitions: an inactive one keeps its users but gains no new ones (FR-MACHINE-002)', async () => {
  const mgr = as('mgr1');
  await seedDefinition('departments/d1', definition());
  await seedDefinition('machine_categories/c2', definition());
  await seedDefinition('spare_parts/p1', { warehouseId: 'w1' });
  for (const path of definitions) await seedDefinition(path, { isActive: false });
  const m = { name: 'New', code: 'M2', productionLineId: 'l1', categoryId: 'c2', status: 'operational', createdAt: ts(), updatedAt: ts() };
  await assertFails(setDoc(doc(mgr, 'machines/m2'), m));
  await assertFails(setDoc(doc(mgr, 'production_lines/l2'), definition({ factoryId: 'f1', createdAt: ts(), updatedAt: ts() })));
  await assertFails(setDoc(doc(mgr, 'warehouses/w2'), definition({ factoryId: 'f1', createdAt: ts(), updatedAt: ts() })));
  await assertFails(updateDoc(doc(as('admin1'), 'users/op1'), { departmentId: 'd1', updatedAt: ts() }));
  await assertFails(stockOp(mgr, { type: 'in', quantity: 1, balanceAfter: 6, uid: 'mgr1', over: { workOrderId: undefined } }));
  // Records that already use it stay editable.
  await assertSucceeds(updateDoc(doc(mgr, 'machines/m1'), { name: 'Renamed', updatedAt: ts() }));
  await assertSucceeds(updateDoc(doc(mgr, 'spare_parts/p1'), { reorderLevel: 3, updatedAt: ts() }));
});

// ------------------------------------------------------------ faults
const fault = (over = {}) => ({
  machineId: 'm1', reporterId: 'op1', title: 'Leak', description: 'Oil leak',
  priority: 'high', status: 'open', reportedAt: ts(), createdAt: ts(), updatedAt: ts(), ...over,
});

test('AC-7.1 operator creates own open fault only', async () => {
  const db = as('op1');
  await assertSucceeds(addDoc(collection(db, 'fault_reports'), fault()));
  await assertFails(addDoc(collection(db, 'fault_reports'), fault({ reporterId: 'op2' })));
  await assertFails(addDoc(collection(db, 'fault_reports'), fault({ status: 'resolved' })));
  await assertFails(addDoc(collection(db, 'fault_reports'), fault({ title: '  ' })));
  await assertFails(addDoc(collection(db, 'fault_reports'), fault({ priority: 'urgent' })));
  await assertFails(addDoc(collection(db, 'fault_reports'), fault({ machineId: 'nope' })));
  await assertFails(addDoc(collection(as('tech1'), 'fault_reports'), fault({ reporterId: 'tech1' })));
});

test('AC-7.2 operator reads only own faults and must filter queries by reporterId', async () => {
  await assertSucceeds(getDoc(doc(as('op1'), 'fault_reports/fr1')));
  await assertFails(getDoc(doc(as('op2'), 'fault_reports/fr1')));
  await assertFails(getDocs(collection(as('op1'), 'fault_reports')));
  await assertSucceeds(getDocs(query(collection(as('op1'), 'fault_reports'), where('reporterId', '==', 'op1'))));
  await assertSucceeds(getDocs(collection(as('mgr1'), 'fault_reports')));
  await assertFails(getDoc(doc(as('tech1'), 'fault_reports/fr1')));
});

test('AC-7.3 fault triage: transitions, summary requirement, inactive machine (P07)', async () => {
  const mgr = as('mgr1');
  const ref = (id) => doc(mgr, `fault_reports/${id}`);
  await assertSucceeds(updateDoc(ref('fr1'), { priority: 'critical', updatedAt: ts() }));            // same-status edit
  await assertFails(updateDoc(ref('fr1'), { status: 'resolved', resolutionSummary: 'x', updatedAt: ts() })); // skips steps
  await assertSucceeds(updateDoc(ref('fr1'), { status: 'triaged', updatedAt: ts() }));
  await assertSucceeds(updateDoc(ref('fr1'), { status: 'in_progress', updatedAt: ts() }));
  await assertFails(updateDoc(ref('fr1'), { status: 'resolved', updatedAt: ts() }));                 // no summary
  await assertSucceeds(updateDoc(ref('fr1'), { status: 'resolved', resolutionSummary: 'Fixed', updatedAt: ts() }));
  await assertFails(updateDoc(ref('fr1'), { status: 'closed', updatedAt: ts() }));                   // no closedAt
  await assertSucceeds(updateDoc(ref('fr1'), { status: 'closed', closedAt: ts(), updatedAt: ts() }));
  await assertFails(updateDoc(ref('fr1'), { status: 'open', updatedAt: ts() }));                     // terminal
  await assertFails(updateDoc(ref('fr1'), { priority: 'low', updatedAt: ts() }));                    // terminal
  await assertFails(deleteDoc(ref('fr1')));
  // Operator/technician cannot triage.
  await assertFails(updateDoc(doc(as('op1'), 'fault_reports/fr1'), { status: 'cancelled', updatedAt: ts() }));
  // Inactive machines accept no new fault reports.
  await updateDoc(doc(mgr, 'machines/m1'), { status: 'inactive', updatedAt: ts() });
  await assertFails(addDoc(collection(as('op1'), 'fault_reports'), fault()));
  await assertFails(addDoc(collection(mgr, 'fault_reports'), fault({ reporterId: 'mgr1' })));
});

test('manager can cancel an open fault and reads all', async () => {
  await assertSucceeds(updateDoc(doc(as('admin1'), 'fault_reports/fr1'), { status: 'cancelled', updatedAt: ts() }));
  await assertSucceeds(getDocs(query(collection(as('admin1'), 'fault_reports'), where('status', '==', 'cancelled'))));
});

test('operator may only edit description of own open fault', async () => {
  const ref = (db) => doc(db, 'fault_reports/fr1');
  await assertSucceeds(updateDoc(ref(as('op1')), { description: 'More detail', updatedAt: ts() }));
  await assertFails(updateDoc(ref(as('op1')), { status: 'closed', updatedAt: ts() }));
  await assertFails(updateDoc(ref(as('op1')), { priority: 'critical', updatedAt: ts() }));
  await assertFails(updateDoc(ref(as('op2')), { description: 'x', updatedAt: ts() }));
  await assertSucceeds(updateDoc(ref(as('mgr1')), { status: 'triaged', priority: 'high', updatedAt: ts() }));
  await assertFails(updateDoc(ref(as('mgr1')), { status: 'resolved', updatedAt: ts() })); // no summary
  await assertFails(deleteDoc(ref(as('admin1'))));
});

// ------------------------------------------------------------ work orders
test('work order read scopes', async () => {
  await assertSucceeds(getDoc(doc(as('tech1'), 'work_orders/wo1')));
  await assertFails(getDoc(doc(as('tech2'), 'work_orders/wo1')));
  await assertSucceeds(getDoc(doc(as('op1'), 'work_orders/wo1'))); // owner of linked fault
  await assertFails(getDoc(doc(as('op2'), 'work_orders/wo1')));
  await assertSucceeds(getDoc(doc(as('mgr1'), 'work_orders/wo1')));
});

test('only managers create work orders; assignee must be a technician', async () => {
  const wo = { title: 'W2', machineId: 'm1', createdById: 'mgr1', priority: 'normal', status: 'open', createdAt: ts(), updatedAt: ts() };
  await assertSucceeds(addDoc(collection(as('mgr1'), 'work_orders'), wo));
  await assertFails(addDoc(collection(as('op1'), 'work_orders'), { ...wo, createdById: 'op1' }));
  await assertFails(addDoc(collection(as('mgr1'), 'work_orders'), { ...wo, status: 'assigned', assignedTechnicianId: 'op1' }));
  await assertSucceeds(addDoc(collection(as('mgr1'), 'work_orders'), { ...wo, status: 'assigned', assignedTechnicianId: 'tech1' }));
});

const woBase = (over = {}) => clean({ title: 'Yeni iş', machineId: 'm1', createdById: 'mgr1', priority: 'normal', status: 'open',
  sourceFaultReportId: 'fr1', machineCodeSnapshot: 'M1', description: 'Açıklama', createdAt: ts(), updatedAt: ts(), ...over });

test('work order create: staff only, active technician, no execution fields (P08)', async () => {
  const mgr = as('mgr1');
  await assertSucceeds(addDoc(collection(mgr, 'work_orders'), woBase()));
  await assertSucceeds(addDoc(collection(as('admin1'), 'work_orders'), woBase({ createdById: 'admin1', status: 'assigned', assignedTechnicianId: 'tech2' })));
  await assertFails(addDoc(collection(mgr, 'work_orders'), woBase({ status: 'open', assignedTechnicianId: 'tech1' })));   // open must be unassigned
  await assertFails(addDoc(collection(mgr, 'work_orders'), woBase({ status: 'assigned' })));                              // assigned needs technician
  await assertFails(addDoc(collection(mgr, 'work_orders'), woBase({ status: 'assigned', assignedTechnicianId: 'off1' }))); // disabled/not technician
  await assertFails(addDoc(collection(mgr, 'work_orders'), woBase({ status: 'in_progress', assignedTechnicianId: 'tech1' })));
  await assertFails(addDoc(collection(mgr, 'work_orders'), woBase({ sourceFaultReportId: 'missing' })));
  await assertFails(addDoc(collection(mgr, 'work_orders'), woBase({ machineId: 'missing' })));
  await assertFails(addDoc(collection(mgr, 'work_orders'), woBase({ title: ' ' })));
  await assertFails(addDoc(collection(as('tech1'), 'work_orders'), woBase({ createdById: 'tech1' })));
  await assertFails(addDoc(collection(as('op1'), 'work_orders'), woBase({ createdById: 'op1' })));
});

test('work order staff update: assign, reassign, cancel, no completion (P08)', async () => {
  const mgr = as('mgr1');
  const open = await assertSucceeds(addDoc(collection(mgr, 'work_orders'), woBase()));
  const ref = doc(mgr, open.path);
  await assertFails(updateDoc(ref, { status: 'assigned', updatedAt: ts() }));                                            // no technician
  await assertFails(updateDoc(ref, { status: 'assigned', assignedTechnicianId: 'off1', updatedAt: ts() }));              // not active technician
  await assertSucceeds(updateDoc(ref, { status: 'assigned', assignedTechnicianId: 'tech1', dueAt: Timestamp.now(), updatedAt: ts() }));
  await assertSucceeds(updateDoc(ref, { assignedTechnicianId: 'tech2', priority: 'high', updatedAt: ts() }));            // reassign
  await assertFails(updateDoc(ref, { status: 'completed', completedAt: ts(), completionSummary: 'x', updatedAt: ts() })); // technician only
  await assertFails(updateDoc(ref, { status: 'in_progress', startedAt: ts(), updatedAt: ts() }));
  await assertFails(updateDoc(ref, { completionSummary: 'x', updatedAt: ts() }));                                        // execution field
  await assertFails(updateDoc(ref, { machineId: 'm1x', updatedAt: ts() }));
  await assertSucceeds(updateDoc(ref, { status: 'cancelled', updatedAt: ts() }));
  await assertFails(updateDoc(ref, { status: 'assigned', updatedAt: ts() }));                                            // terminal
  await assertFails(deleteDoc(ref));
});

test('work order: disabled assignee does not block cancelling; started work cannot be cancelled (P08)', async () => {
  const mgr = as('mgr1');
  await env.withSecurityRulesDisabled(async (c) => {
    const db = c.firestore();
    await setDoc(doc(db, 'users/tech3'), userDoc('technician', { status: 'inactive' }));
    await setDoc(doc(db, 'work_orders/woX'), { title: 'X', machineId: 'm1', assignedTechnicianId: 'tech3', createdById: 'mgr1', priority: 'normal', status: 'assigned', createdAt: Timestamp.now(), updatedAt: Timestamp.now() });
    await setDoc(doc(db, 'work_orders/woY'), { title: 'Y', machineId: 'm1', assignedTechnicianId: 'tech1', createdById: 'mgr1', priority: 'normal', status: 'in_progress', startedAt: Timestamp.now(), createdAt: Timestamp.now(), updatedAt: Timestamp.now() });
  });
  await assertSucceeds(updateDoc(doc(mgr, 'work_orders/woX'), { priority: 'high', updatedAt: ts() })); // assignee unchanged: not re-validated
  await assertFails(addDoc(collection(mgr, 'work_orders'), woBase({ status: 'assigned', assignedTechnicianId: 'tech3' }))); // new assignment needs an active technician
  await assertSucceeds(updateDoc(doc(mgr, 'work_orders/woX'), { status: 'cancelled', updatedAt: ts() }));
  await assertFails(updateDoc(doc(mgr, 'work_orders/woY'), { status: 'cancelled', updatedAt: ts() }));
  await assertSucceeds(updateDoc(doc(mgr, 'work_orders/woY'), { dueAt: Timestamp.now(), updatedAt: ts() }));
});

test('AC-8.3 work order queries: technician own, operator linked, staff all (P08)', async () => {
  const q = (db, ...c) => getDocs(query(collection(db, 'work_orders'), ...c));
  await assertSucceeds(q(as('tech1'), where('assignedTechnicianId', '==', 'tech1')));
  await assertFails(q(as('tech1'), where('assignedTechnicianId', '==', 'tech2')));
  await assertFails(q(as('tech1')));
  await assertSucceeds(q(as('mgr1'), where('status', '==', 'assigned')));
  await assertSucceeds(q(as('op1'), where('sourceFaultReportId', '==', 'fr1')));   // own fault's work order
  await assertFails(q(as('op2'), where('sourceFaultReportId', '==', 'fr1')));      // someone else's fault
  await assertFails(q(as('op1')));
  await assertSucceeds(getDocs(query(collection(as('mgr1'), 'users'), where('roleId', '==', 'technician'), where('status', '==', 'active'))));
  await assertFails(getDocs(query(collection(as('tech1'), 'users'), where('roleId', '==', 'technician'))));
});

test('AC-8.2 assigned technician can only progress allowed fields', async () => {
  const ref = (db) => doc(db, 'work_orders/wo1');
  await assertFails(updateDoc(ref(as('tech2')), { status: 'in_progress', startedAt: ts(), updatedAt: ts() }));
  await assertFails(updateDoc(ref(as('tech1')), { priority: 'critical', updatedAt: ts() }));
  await assertFails(updateDoc(ref(as('tech1')), { assignedTechnicianId: 'tech2', updatedAt: ts() }));
  await assertFails(updateDoc(ref(as('tech1')), { status: 'completed', completedAt: ts(), completionSummary: 'done', updatedAt: ts() })); // skips in_progress
  await assertSucceeds(updateDoc(ref(as('tech1')), { status: 'in_progress', startedAt: ts(), updatedAt: ts() }));
  await assertFails(updateDoc(ref(as('tech1')), { status: 'completed', completedAt: ts(), updatedAt: ts() })); // no summary
  await assertFails(updateDoc(ref(as('tech1')), { status: 'completed', completedAt: Timestamp.now(), completionSummary: 'done', updatedAt: ts() })); // completedAt must be server time
  await assertSucceeds(updateDoc(ref(as('tech1')), { status: 'completed', completedAt: ts(), completionSummary: 'done', updatedAt: ts() }));
  await assertFails(updateDoc(ref(as('tech1')), { completionSummary: 'edit after completion', updatedAt: ts() })); // terminal
  await assertFails(deleteDoc(ref(as('mgr1'))));
});

// ------------------------------------------------------------ inventory / history
const movement = (over = {}) => clean({
  sparePartId: 'p1', warehouseId: 'w1', type: 'out', quantity: 1, performedById: 'tech1',
  workOrderId: 'wo1', occurredAt: ts(), createdAt: ts(), updatedAt: ts(), ...over,
});

const startWo = () => env.withSecurityRulesDisabled(async (c) => {
  await updateDoc(doc(c.firestore(), 'work_orders/wo1'), { status: 'in_progress', startedAt: Timestamp.now() });
});

// One atomic batch: new ledger entry + new balance (what the app's transaction writes).
const stockOp = async (db, { type, quantity, balanceAfter, uid, part = 'p1', over = {}, partOver = {} }) => {
  const mref = doc(collection(db, 'stock_movements'));
  const batch = writeBatch(db);
  batch.set(mref, movement({ type, quantity, balanceAfter, performedById: uid, ...over }));
  batch.update(doc(db, `spare_parts/${part}`), { quantityOnHand: balanceAfter, lastMovementId: mref.id, updatedAt: ts(), ...partOver });
  return batch.commit();
};

test('AC-10.1 stock: in/out/adjustment move the balance only together with a ledger entry', async () => {
  // direct balance edit and lone ledger entry are both denied
  await assertFails(updateDoc(doc(as('mgr1'), 'spare_parts/p1'), { quantityOnHand: 50, updatedAt: ts() }));
  await assertFails(addDoc(collection(as('mgr1'), 'stock_movements'), movement({ performedById: 'mgr1', type: 'in', workOrderId: undefined, balanceAfter: 6 })));
  await assertSucceeds(stockOp(as('mgr1'), { type: 'in', quantity: 3, balanceAfter: 8, uid: 'mgr1', over: { workOrderId: undefined } }));
  await assertFails(stockOp(as('mgr1'), { type: 'in', quantity: 3, balanceAfter: 9, uid: 'mgr1', over: { workOrderId: undefined } })); // wrong arithmetic
  await assertSucceeds(stockOp(as('admin1'), { type: 'out', quantity: 2, balanceAfter: 6, uid: 'admin1', over: { workOrderId: undefined } }));
  await assertFails(stockOp(as('mgr1'), { type: 'out', quantity: 7, balanceAfter: -1, uid: 'mgr1', over: { workOrderId: undefined } })); // negative stock
  await assertFails(stockOp(as('mgr1'), { type: 'adjustment', quantity: 1, balanceAfter: 5, uid: 'mgr1', over: { workOrderId: undefined } })); // no note
  await assertSucceeds(stockOp(as('mgr1'), { type: 'adjustment', quantity: 1, balanceAfter: 5, uid: 'mgr1', over: { workOrderId: undefined, note: 'Sayım düzeltmesi' } }));
  // a stale write (computed from an old balance) is rejected by the server arithmetic
  await assertFails(stockOp(as('mgr1'), { type: 'in', quantity: 3, balanceAfter: 5, uid: 'mgr1', over: { workOrderId: undefined } }));
  await assertFails(stockOp(as('op1'), { type: 'in', quantity: 1, balanceAfter: 6, uid: 'op1', over: { workOrderId: undefined } }));
});

test('AC-10.4 stock ledger is append-only and role scoped', async () => {
  await startWo();
  await assertSucceeds(stockOp(as('tech1'), { type: 'out', quantity: 1, balanceAfter: 4, uid: 'tech1' }));
  await assertFails(stockOp(as('tech2'), { type: 'out', quantity: 1, balanceAfter: 3, uid: 'tech2' })); // not assigned
  await assertFails(stockOp(as('tech1'), { type: 'in', quantity: 1, balanceAfter: 5, uid: 'tech1' })); // technician cannot add stock
  await assertFails(stockOp(as('tech1'), { type: 'out', quantity: 0, balanceAfter: 4, uid: 'tech1' }));
  // a technician cannot edit the catalog or set the balance alone
  await assertFails(updateDoc(doc(as('tech1'), 'spare_parts/p1'), { quantityOnHand: 99, updatedAt: ts() }));
  await assertFails(updateDoc(doc(as('tech1'), 'spare_parts/p1'), { reorderLevel: 9, updatedAt: ts() }));
  const mref = doc(collection(as('mgr1'), 'stock_movements'));
  const db = as('mgr1');
  const batch = writeBatch(db);
  batch.set(doc(db, mref.path), movement({ performedById: 'mgr1', type: 'in', workOrderId: undefined, quantity: 2, balanceAfter: 6 }));
  batch.update(doc(db, 'spare_parts/p1'), { quantityOnHand: 6, lastMovementId: mref.id, updatedAt: ts() });
  await assertSucceeds(batch.commit());
  await assertFails(updateDoc(doc(as('admin1'), mref.path), { quantity: 9, updatedAt: ts() }));
  await assertFails(deleteDoc(doc(as('admin1'), mref.path)));
  await assertFails(getDoc(doc(as('op1'), mref.path)));
  await assertFails(getDoc(doc(as('tech1'), mref.path))); // someone else's movement
});

test('AC-10.5 technician consumption needs assigned work that is in progress', async () => {
  // wo1 is only "assigned" (not started)
  await assertFails(stockOp(as('tech1'), { type: 'out', quantity: 1, balanceAfter: 4, uid: 'tech1' }));
  await startWo();
  await assertSucceeds(stockOp(as('tech1'), { type: 'out', quantity: 1, balanceAfter: 4, uid: 'tech1' }));
  await assertFails(stockOp(as('tech1'), { type: 'out', quantity: 1, balanceAfter: 3, uid: 'tech1', over: { workOrderId: undefined } })); // no work order
});

test('spare part catalog: staff create at zero stock, edits keep the balance (P10)', async () => {
  const base = { name: 'Yeni', code: 'N1', unit: 'adet', quantityOnHand: 0, reorderLevel: 2, isActive: true, createdAt: ts(), updatedAt: ts() };
  await assertSucceeds(setDoc(doc(as('mgr1'), 'spare_parts/n1'), base));
  await assertFails(setDoc(doc(as('mgr1'), 'spare_parts/n2'), { ...base, quantityOnHand: 10 })); // opening stock must be a movement
  await assertFails(setDoc(doc(as('tech1'), 'spare_parts/n3'), base));
  await assertSucceeds(updateDoc(doc(as('mgr1'), 'spare_parts/n1'), { reorderLevel: 4, isActive: false, updatedAt: ts() }));
  await assertFails(deleteDoc(doc(as('mgr1'), 'spare_parts/n1')));
  await assertSucceeds(getDoc(doc(as('tech1'), 'spare_parts/p1')));
  await assertFails(getDoc(doc(as('op1'), 'spare_parts/p1')));
});

const seedPlan = (over = {}) => env.withSecurityRulesDisabled(async (c) => {
  await setDoc(doc(c.firestore(), 'maintenance_plans/mp1'), { name: 'P', machineId: 'm1', intervalDays: 30, nextDueAt: Timestamp.fromMillis(Date.now() - 1000), status: 'active', createdById: 'mgr1', createdAt: Timestamp.now(), updatedAt: Timestamp.now(), ...over });
});

const completeWo = (id = 'wo1') => env.withSecurityRulesDisabled(async (c) => {
  await updateDoc(doc(c.firestore(), `work_orders/${id}`), { status: 'completed', startedAt: Timestamp.now(), completedAt: Timestamp.now(), completionSummary: 'x' });
});

test('AC-13.4 technician can check for a missing record of assigned work only (P13)', async () => {
  // recordForWorkOrder(), createRecord() and recordMovement() read it first.
  const get = (uid, id) => getDoc(doc(as(uid), `maintenance_records/${id}`));
  assert.equal((await assertSucceeds(get('tech1', 'wo_wo1'))).exists(), false);
  await assertSucceeds(get('mgr1', 'wo_wo1'));
  await assertFails(get('tech2', 'wo_wo1'));   // someone else's work
  await assertFails(get('op1', 'wo_wo1'));
  await assertFails(get('tech1', 'wo_nope'));
  await assertFails(get('tech1', 'wo1'));      // not a work-order record id
  // An existing record stays hidden from other technicians.
  await env.withSecurityRulesDisabled((c) => setDoc(doc(c.firestore(), 'maintenance_records/wo_wo1'),
    { machineId: 'm1', performedById: 'tech1', workOrderId: 'wo1', performedAt: Timestamp.now(), summary: 'S', createdAt: Timestamp.now(), updatedAt: Timestamp.now() }));
  await assertSucceeds(get('tech1', 'wo_wo1'));
  await assertFails(get('tech2', 'wo_wo1'));
});

test('AC-9.3 maintenance records: technician only for assigned completed work; one per work order; no deletes', async () => {
  const rec = (over = {}) => clean({ machineId: 'm1', performedById: 'tech1', workOrderId: 'wo1', performedAt: Timestamp.now(), summary: 'Done', createdAt: ts(), updatedAt: ts(), ...over });
  const at = (db, id, data) => setDoc(doc(db, `maintenance_records/${id}`), data);
  await assertFails(at(as('tech1'), 'wo_wo1', rec()));                           // work order not completed yet
  await completeWo();
  await seedPlan();
  await assertSucceeds(at(as('tech1'), 'wo_wo1', rec()));
  await assertFails(at(as('tech1'), 'wo_wo1', rec()));                           // duplicate (update path denies)
  await assertFails(addDoc(collection(as('tech1'), 'maintenance_records'), rec())); // wrong id for a work-order record
  await assertFails(at(as('mgr1'), 'wo_wo1', rec({ performedById: 'mgr1' })));   // manager cannot duplicate either
  await assertFails(at(as('tech2'), 'wo_wo1', rec({ performedById: 'tech2' })));
  await assertFails(at(as('op1'), 'wo_wo1', rec({ performedById: 'op1' })));
  await assertFails(addDoc(collection(as('tech1'), 'maintenance_records'), rec({ workOrderId: undefined }))); // technician needs assigned work
  await assertFails(addDoc(collection(as('tech1'), 'maintenance_records'), rec({ planId: 'mp1' })));            // technician cannot touch plans
  await assertFails(at(as('mgr1'), 'wo_x', rec({ performedById: 'mgr1', machineId: 'nope' })));
  await assertFails(addDoc(collection(as('mgr1'), 'maintenance_records'), rec({ performedById: 'mgr1', workOrderId: undefined, performedAt: Timestamp.fromMillis(Date.now() + 3600e3) }))); // future
  const r = await assertSucceeds(addDoc(collection(as('mgr1'), 'maintenance_records'), rec({ performedById: 'mgr1', workOrderId: undefined, planId: 'mp1' })));
  await assertSucceeds(updateDoc(doc(as('mgr1'), r.path), { summary: 'Corrected', updatedAt: ts() }));
  await assertFails(updateDoc(doc(as('mgr1'), r.path), { performedById: 'x', updatedAt: ts() }));
  await assertFails(deleteDoc(doc(as('admin1'), r.path)));
  await assertFails(getDoc(doc(as('op1'), r.path)));
});

const planDoc = (over = {}) => ({ name: 'Yağlama', machineId: 'm1', intervalDays: 30, nextDueAt: Timestamp.fromMillis(Date.now() + 864e5), status: 'active', createdById: 'mgr1', createdAt: ts(), updatedAt: ts(), ...over });

test('maintenance plans: staff manage, status flow, technician read only (P09)', async () => {
  const mgr = as('mgr1');
  await assertSucceeds(setDoc(doc(mgr, 'maintenance_plans/p9'), planDoc()));
  await assertFails(setDoc(doc(mgr, 'maintenance_plans/p10'), planDoc({ intervalDays: 0 })));
  await assertFails(setDoc(doc(mgr, 'maintenance_plans/p11'), planDoc({ machineId: 'nope' })));
  await assertFails(setDoc(doc(mgr, 'maintenance_plans/p12'), planDoc({ name: ' ' })));
  await assertFails(setDoc(doc(as('tech1'), 'maintenance_plans/p13'), planDoc({ createdById: 'tech1' })));
  await assertFails(setDoc(doc(as('op1'), 'maintenance_plans/p14'), planDoc({ createdById: 'op1' })));
  await assertSucceeds(getDoc(doc(as('tech1'), 'maintenance_plans/p9')));
  await assertFails(getDoc(doc(as('op1'), 'maintenance_plans/p9')));
  const ref = doc(mgr, 'maintenance_plans/p9');
  await assertSucceeds(updateDoc(ref, { intervalDays: 45, updatedAt: ts() }));
  await assertSucceeds(updateDoc(ref, { status: 'paused', updatedAt: ts() }));
  await assertSucceeds(updateDoc(ref, { status: 'active', updatedAt: ts() }));
  await assertFails(updateDoc(ref, { machineId: 'm2x', updatedAt: ts() }));
  await assertSucceeds(updateDoc(ref, { status: 'retired', updatedAt: ts() }));
  await assertFails(updateDoc(ref, { status: 'active', updatedAt: ts() }));      // retired is terminal
  await assertFails(updateDoc(doc(as('tech1'), 'maintenance_plans/p9'), { status: 'paused', updatedAt: ts() }));
  await assertFails(deleteDoc(ref));
});

test('maintenance record against a paused plan is denied; completing updates the plan (P09)', async () => {
  await seedPlan();
  const mgr = as('mgr1');
  const rec = (over = {}) => clean({ machineId: 'm1', performedById: 'mgr1', planId: 'mp1', performedAt: Timestamp.now(), summary: 'Done', createdAt: ts(), updatedAt: ts(), ...over });
  await assertSucceeds(addDoc(collection(mgr, 'maintenance_records'), rec()));
  // The plan's next due date moves forward after a completed maintenance.
  await assertSucceeds(updateDoc(doc(mgr, 'maintenance_plans/mp1'), { lastCompletedAt: Timestamp.now(), nextDueAt: Timestamp.fromMillis(Date.now() + 30 * 864e5), updatedAt: ts() }));
  await assertSucceeds(updateDoc(doc(mgr, 'maintenance_plans/mp1'), { status: 'paused', updatedAt: ts() }));
  await assertFails(addDoc(collection(mgr, 'maintenance_records'), rec()));
  const q = (db, ...c) => getDocs(query(collection(db, 'maintenance_records'), ...c));
  await assertSucceeds(q(as('tech1'), where('performedById', '==', 'tech1')));
  await assertFails(q(as('tech1')));
  await assertSucceeds(q(mgr, where('machineId', '==', 'm1')));
  await assertSucceeds(q(mgr, where('planId', '==', 'mp1')));
});

// ------------------------------------------------------------ P11 admin
const roleDoc = (over = {}) => clean({ name: 'Rol', description: 'Açıklama', isSystem: true, createdAt: ts(), updatedAt: ts(), ...over });

test('AC-11.4 roles: exactly four fixed roles, Admin-only writes, no deletes (P11)', async () => {
  for (const id of ['admin', 'maintenance_manager', 'technician', 'operator']) {
    await assertSucceeds(setDoc(doc(as('admin1'), `roles/${id}`), roleDoc({ name: id })));
  }
  await assertFails(setDoc(doc(as('admin1'), 'roles/superuser'), roleDoc())); // fifth role
  await assertFails(setDoc(doc(as('admin1'), 'roles/custom'), roleDoc({ isSystem: false })));
  await assertFails(setDoc(doc(as('admin1'), 'roles/technician'), roleDoc({ isSystem: false })));
  await assertFails(setDoc(doc(as('mgr1'), 'roles/technician'), roleDoc()));
  await assertFails(setDoc(doc(as('tech1'), 'roles/technician'), roleDoc()));
  await assertSucceeds(updateDoc(doc(as('admin1'), 'roles/technician'), { description: 'Yeni açıklama', updatedAt: ts() }));
  await assertFails(updateDoc(doc(as('mgr1'), 'roles/technician'), { description: 'x', updatedAt: ts() }));
  await assertFails(deleteDoc(doc(as('admin1'), 'roles/technician')));
  await assertSucceeds(getDoc(doc(as('op1'), 'roles/technician'))); // read-only for signed-in users
  await assertFails(getDoc(doc(anon(), 'roles/technician')));
});

test('permissions: Admin maintains definitions, never deleted (P11)', async () => {
  const perm = (over = {}) => clean({ name: 'Makine oku', resource: 'machines', action: 'read', createdAt: ts(), updatedAt: ts(), ...over });
  await assertSucceeds(setDoc(doc(as('admin1'), 'permissions/machines.read'), perm()));
  await assertFails(setDoc(doc(as('mgr1'), 'permissions/machines.write'), perm()));
  await assertFails(setDoc(doc(as('admin1'), 'permissions/bad'), perm({ action: '' })));
  await assertSucceeds(updateDoc(doc(as('admin1'), 'permissions/machines.read'), { description: 'Okuma', updatedAt: ts() }));
  await assertFails(deleteDoc(doc(as('admin1'), 'permissions/machines.read')));
  await assertFails(getDoc(doc(as('mgr1'), 'permissions/machines.read')));
  await assertSucceeds(getDoc(doc(as('admin1'), 'permissions/machines.read')));
});

test('AC-11.2 user administration: Admin assigns roles and deactivates; others and self are denied (P11)', async () => {
  const ref = (db, id) => doc(db, `users/${id}`);
  await assertSucceeds(updateDoc(ref(as('admin1'), 'op1'), { roleId: 'technician', updatedAt: ts() }));
  await assertSucceeds(updateDoc(ref(as('admin1'), 'op1'), { roleId: 'maintenance_manager', departmentId: deleteField(), updatedAt: ts() }));
  await assertSucceeds(updateDoc(ref(as('admin1'), 'op2'), { status: 'inactive', updatedAt: ts() }));
  await assertSucceeds(updateDoc(ref(as('admin1'), 'op2'), { status: 'active', factoryId: 'f1', jobTitle: 'Usta', updatedAt: ts() }));
  await assertFails(updateDoc(ref(as('admin1'), 'op2'), { factoryId: 'missing', updatedAt: ts() })); // unknown factory
  await assertFails(updateDoc(ref(as('admin1'), 'op2'), { email: 'new@example.com', updatedAt: ts() })); // email fixed
  await assertFails(updateDoc(ref(as('admin1'), 'op2'), { roleId: 'god', updatedAt: ts() })); // fifth role
  // self: no role or status change, even for Admin
  await assertFails(updateDoc(ref(as('admin1'), 'admin1'), { roleId: 'operator', updatedAt: ts() }));
  await assertFails(updateDoc(ref(as('admin1'), 'admin1'), { status: 'inactive', updatedAt: ts() }));
  await assertSucceeds(updateDoc(ref(as('admin1'), 'admin1'), { jobTitle: 'Yönetici', updatedAt: ts() }));
  // everyone else: denied
  await assertFails(updateDoc(ref(as('mgr1'), 'op2'), { roleId: 'technician', updatedAt: ts() }));
  await assertFails(updateDoc(ref(as('mgr1'), 'op2'), { status: 'inactive', updatedAt: ts() }));
  await assertFails(updateDoc(ref(as('tech1'), 'tech1'), { roleId: 'admin', updatedAt: ts() }));
  await assertFails(updateDoc(ref(as('op1'), 'op1'), { roleId: 'admin', updatedAt: ts() }));
  await assertFails(deleteDoc(ref(as('admin1'), 'op2')));
  await assertSucceeds(getDocs(query(collection(as('admin1'), 'users'), where('roleId', '==', 'operator'))));
  await assertFails(getDocs(collection(as('mgr1'), 'users')));
});

test('AC-11.5 manager assignment chooser sees only active technicians (P11)', async () => {
  const db = as('mgr1');
  const q = query(collection(db, 'users'), where('roleId', '==', 'technician'), where('status', '==', 'active'));
  const snap = await assertSucceeds(getDocs(q));
  assert.deepEqual(snap.docs.map((d) => d.id).sort(), ['tech1', 'tech2']);
  await assertFails(getDocs(query(collection(db, 'users'), where('roleId', '==', 'operator'))));
  await assertFails(getDocs(query(collection(db, 'users'), where('roleId', '==', 'technician')))); // may include inactive
  await assertFails(getDoc(doc(db, 'users/admin1')));
  await assertFails(getDocs(query(collection(as('tech1'), 'users'), where('roleId', '==', 'technician'), where('status', '==', 'active'))));
});

test('AC-12.2 report queries: scoped count and list per role, unscoped denied (P12)', async () => {
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    const now = Timestamp.now();
    await setDoc(doc(db, 'fault_reports/fr2'), { machineId: 'm1', reporterId: 'op2', title: 'T', description: 'D', priority: 'normal', status: 'open', reportedAt: now, createdAt: now, updatedAt: now });
    await setDoc(doc(db, 'work_orders/wo2'), { title: 'W2', machineId: 'm1', assignedTechnicianId: 'tech2', createdById: 'mgr1', priority: 'normal', status: 'assigned', createdAt: now, updatedAt: now });
    for (const by of ['tech1', 'tech2']) {
      await setDoc(doc(db, `maintenance_records/r_${by}`), { machineId: 'm1', performedById: by, performedAt: now, summary: 'S', createdAt: now, updatedAt: now });
    }
    await setDoc(doc(db, 'maintenance_plans/pl1'), { name: 'P', machineId: 'm1', intervalDays: 30, nextDueAt: now, status: 'active', createdById: 'mgr1', createdAt: now, updatedAt: now });
  });
  const since = Timestamp.fromMillis(Date.now() - 30 * 86400000);
  const until = Timestamp.fromMillis(Date.now() + 30 * 86400000);
  // Same shape as reportQueryFor(): owner, status, date range, order.
  const q = (uid, col, field, { owner, status } = {}) => query(collection(as(uid), col),
    ...(owner ? [where(owner, '==', uid)] : []),
    ...(status ? [where('status', '==', status)] : []),
    ...(field === 'name' ? [orderBy('name')]
      : field === 'nextDueAt' ? [where(field, '<=', until), orderBy(field)]
        : [where(field, '>=', since), orderBy(field, 'desc')]));
  const ok = async (n, ...a) => {
    assert.equal((await assertSucceeds(getCountFromServer(q(...a)))).data().count, n);
    assert.equal((await assertSucceeds(getDocs(query(q(...a), limit(20))))).size, n);
  };
  const denied = async (...a) => {
    await assertFails(getCountFromServer(q(...a)));
    await assertFails(getDocs(query(q(...a), limit(20))));
  };
  for (const staff of ['admin1', 'mgr1']) {
    await ok(2, staff, 'fault_reports', 'reportedAt', { status: 'open' });
    await ok(2, staff, 'work_orders', 'createdAt');
    await ok(2, staff, 'maintenance_records', 'performedAt');
    await ok(1, staff, 'maintenance_plans', 'nextDueAt', { status: 'active' });
    await ok(1, staff, 'machines', 'name', { status: 'operational' });
  }
  await ok(1, 'tech1', 'work_orders', 'createdAt', { owner: 'assignedTechnicianId', status: 'assigned' });
  await ok(1, 'tech1', 'maintenance_records', 'performedAt', { owner: 'performedById' });
  await ok(1, 'op1', 'fault_reports', 'reportedAt', { owner: 'reporterId', status: 'open' });
  await denied('tech1', 'work_orders', 'createdAt');
  await denied('tech1', 'maintenance_records', 'performedAt');
  await denied('tech1', 'fault_reports', 'reportedAt');
  await denied('op1', 'fault_reports', 'reportedAt');
  await denied('op1', 'work_orders', 'createdAt');
  await denied('op1', 'maintenance_records', 'performedAt');
  await denied('op1', 'maintenance_plans', 'nextDueAt');
  await denied('off1', 'fault_reports', 'reportedAt', { owner: 'reporterId' });
});

// ------------------------------------------------------------ fault photos
const photo = (size = 1000, extra = {}) => ({ data: Bytes.fromUint8Array(new Uint8Array(size)), createdAt: ts(), ...extra });
const photoRef = (uid, slot, fault = 'fr1') => doc(as(uid), `fault_reports/${fault}/photos/${slot}`);
const seed = (path, data) => env.withSecurityRulesDisabled((ctx) => updateDoc(doc(ctx.firestore(), path), data));

test('AC-18.5 fault photos: the reporter adds up to photoCount small photos while the fault is open', async () => {
  // No photoCount on the fault: nothing may be added.
  await assertFails(setDoc(photoRef('op1', '1'), photo()));
  await seed('fault_reports/fr1', { photoCount: 2 });
  await assertSucceeds(setDoc(photoRef('op1', '1'), photo(300 * 1024)));
  await assertFails(setDoc(photoRef('op1', '2'), photo(300 * 1024 + 1)));  // too big
  await assertFails(setDoc(photoRef('op1', '2'), photo(0)));
  await assertFails(setDoc(photoRef('op1', '2'), { data: 'text', createdAt: ts() }));
  await assertFails(setDoc(photoRef('op1', '2'), photo(10, { note: 'x' })));
  await assertFails(setDoc(photoRef('op1', '2'), { ...photo(), createdAt: Timestamp.fromMillis(0) }));
  await assertFails(setDoc(photoRef('op1', '3'), photo()));                // above photoCount
  for (const slot of ['0', 'x', '02']) await assertFails(setDoc(photoRef('op1', slot), photo()));
  for (const uid of ['op2', 'mgr1', 'tech1', 'off1']) await assertFails(setDoc(photoRef(uid, '2'), photo()));
  await assertFails(setDoc(doc(anon(), 'fault_reports/fr1/photos/2'), photo()));
  // Photos are never replaced or removed.
  await assertFails(setDoc(photoRef('op1', '1'), photo()));
  await assertFails(deleteDoc(photoRef('admin1', '1')));
  await seed('fault_reports/fr1', { status: 'triaged' });
  await assertFails(setDoc(photoRef('op1', '2'), photo()));
});

test('AC-18.6 fault photos: read by the reporter, staff and the technician of the linked order only', async () => {
  await seed('fault_reports/fr1', { photoCount: 1 });
  await assertSucceeds(setDoc(photoRef('op1', '1'), photo()));
  for (const uid of ['op1', 'mgr1', 'admin1']) {
    await assertSucceeds(getDoc(photoRef(uid, '1')));
    await assertFails(getDocs(collection(as(uid), 'fault_reports/fr1/photos')));
  }
  await assertFails(getDoc(photoRef('tech1', '1'))); // not linked yet
  await assertSucceeds(updateDoc(doc(as('mgr1'), 'fault_reports/fr1'), { photoWorkOrderId: 'wo1', updatedAt: ts() }));
  await assertSucceeds(getDoc(photoRef('tech1', '1')));
  for (const uid of ['tech2', 'op2', 'off1']) await assertFails(getDoc(photoRef(uid, '1')));
  // The new assignee gains access and the old one loses it.
  await seed('work_orders/wo1', { assignedTechnicianId: 'tech2' });
  await assertSucceeds(getDoc(photoRef('tech2', '1')));
  await assertFails(getDoc(photoRef('tech1', '1')));
});

test('AC-18.6 fault photo fields: count is fixed at creation, the order link is staff-only and must match', async () => {
  const fault = (extra) => ({ machineId: 'm1', reporterId: 'op1', title: 'T', description: 'D', priority: 'normal', status: 'open', reportedAt: ts(), createdAt: ts(), updatedAt: ts(), ...extra });
  const faults = collection(as('op1'), 'fault_reports');
  await assertSucceeds(addDoc(faults, fault({ photoCount: 3 })));
  for (const photoCount of [0, 4, 1.5, '1']) await assertFails(addDoc(faults, fault({ photoCount })));
  await assertFails(addDoc(faults, fault({ photoWorkOrderId: 'wo1' })));
  await assertFails(updateDoc(doc(as('op1'), 'fault_reports/fr1'), { photoCount: 1, updatedAt: ts() }));
  await assertFails(updateDoc(doc(as('op1'), 'fault_reports/fr1'), { photoWorkOrderId: 'wo1', updatedAt: ts() }));
  await assertFails(updateDoc(doc(as('mgr1'), 'fault_reports/fr1'), { photoCount: 1, updatedAt: ts() }));
  await seed('work_orders/wo1', { sourceFaultReportId: null });
  await assertFails(updateDoc(doc(as('mgr1'), 'fault_reports/fr1'), { photoWorkOrderId: 'wo1', updatedAt: ts() }));

  // The app creates the order and links it in one batch.
  const db = as('mgr1');
  const link = (order, uid = db) => {
    const b = writeBatch(uid);
    b.set(doc(uid, 'work_orders/wo9'), { title: 'W', machineId: 'm1', sourceFaultReportId: 'fr1', assignedTechnicianId: 'tech1', createdById: 'mgr1', priority: 'normal', status: 'assigned', faultPhotoCount: 2, createdAt: ts(), updatedAt: ts(), ...order });
    b.update(doc(uid, 'fault_reports/fr1'), { photoWorkOrderId: 'wo9', updatedAt: ts() });
    return b.commit();
  };
  await assertFails(link({ faultPhotoCount: 9 }));
  await assertSucceeds(link({}));
  // Triage keeps working on a linked fault.
  await assertSucceeds(updateDoc(doc(db, 'fault_reports/fr1'), { status: 'triaged', updatedAt: ts() }));
  await assertFails(updateDoc(doc(as('tech1'), 'work_orders/wo9'), { faultPhotoCount: 1, updatedAt: ts() }));
});
