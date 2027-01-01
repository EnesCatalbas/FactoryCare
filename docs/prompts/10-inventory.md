# Prompt 10 — Inventory and stock ledger

## Objective
Implement spare-part/depot visibility and transaction-safe stock movements.

## Read
`CLAUDE.md`, `docs/03-technical-architecture.md`, `docs/04-database-design.md`, `docs/06-authentication-authorization.md`, `docs/07-navigation-and-screen-flow.md`, `docs/08-business-rules.md`, `docs/modules/inventory-management.md`.

## Scope
Inspect existing maintenance integration and preserve it. Implement screens 20–21 using `spare_parts`, `warehouses`, `stock_movements`, linked to `work_orders` and `maintenance_records`. Admin/Manager maintain catalog and add stock; assigned Technician reports consumption only within assigned work.

## Authorization and errors
Do not allow direct client edits to `quantityOnHand`. For a movement, read current balance, reject insufficient stock, update balance and append movement in one Firestore transaction. Keep movement immutable and require positive quantity, valid references/type and reason where relevant. Rules enforce roles and assignment. Handle contention/retry, offline, permission and validation in Turkish without false success.

## Tests and acceptance
Test in/out balance, no negative stock, concurrent/stale balance, no movement update/delete, technician assignment restriction, and maintenance linkage. Accept when retry/abort leaves both ledger and balance consistent.

## Out of scope and report
No purchasing, supplier, ERP, barcode, offline ledger, Storage or extra collection. Report changed files, tests/checks and results, remaining issues.

## Acceptance criteria (added after implementation)
- **AC-10.1** Stock in and out change the balance together with a ledger entry. Test: `inventory_test.dart` — "stock in adds to the balance and appends one ledger entry"; `rules.test.mjs` — "stock: in/out/adjustment move the balance only together with a ledger entry"
- **AC-10.2** Stock never becomes negative. Test: `inventory_test.dart` — "stock out reduces the balance; never below zero"
- **AC-10.3** A stale balance aborts and leaves balance and ledger consistent. Test: `inventory_test.dart` — "stale balance aborts, shows the current balance, retry works", "an aborted transaction leaves balance and ledger consistent"
- **AC-10.4** Movements cannot be changed or deleted. Test: `rules.test.mjs` — "stock ledger is append-only and role scoped"
- **AC-10.5** A Technician consumes parts only on assigned, started work. Test: `inventory_test.dart` — "work that is not started blocks consumption"; `rules.test.mjs` — "technician consumption needs assigned work that is in progress"
- **AC-10.6** The maintenance record links the consumed parts. Test: `inventory_test.dart` — "the maintenance record lists and links the consumed parts"

## Outputs
`lib/features/inventory/`, `test/features/inventory/inventory_test.dart`.
