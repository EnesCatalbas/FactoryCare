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
