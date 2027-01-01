# Prompt 08 — Work orders and technician assignment

## Objective
Implement manager work-order creation/assignment and technician execution with server-enforced scope.

## Read
`CLAUDE.md`, `docs/03-technical-architecture.md`, `docs/04-database-design.md`, `factorycare/prompts/Screen/Design.md`, `factorycare/prompts/Security/`, `factorycare/prompts/Screen/Navigation.md`, `factorycare/prompts/Rules/`, `factorycare/prompts/Modules/WorkOrder/`.

## Scope
Inspect project and preserve fault, machine, auth and unrelated behavior. Implement screens 16–17 using `work_orders`, `fault_reports`, `machines`, `users`. Manager/Admin create and assign an active Technician; Technician sees and updates only assigned work. Maintain linked source fault and machine snapshots.

## Authorization and errors
Rules enforce assignee read/update and restrict changed fields; a role-based UI alone is insufficient. Apply `open → assigned → in_progress → completed` and allowed cancellation. Completion requires timestamp and summary. Handle unassigned/disabled technician, stale status, permission, network and validation errors in Turkish; don’t overwrite concurrent manager changes silently.

## Tests and acceptance
Test creation from fault, assignment, assigned technician progression, non-assignee denial, operator’s linked summary, required completion summary and cancellation. Accept no physical deletion of operational work history.

## Out of scope and report
No SLA engine, approval chain, automated dispatch, notifications platform, or extra collection. Report changed files, tests/checks and outcomes, remaining issues.

## Acceptance criteria (added after implementation)
- **AC-8.1** A Manager creates a work order from a fault and assigns an active Technician. Test: `work_order_test.dart` — "created from a fault: prefilled, linked, unassigned", "assigns a technician to an open order"
- **AC-8.2** The assigned Technician starts and completes with a summary. Test: `work_order_test.dart` — "assigned technician starts then completes with a summary"; `rules.test.mjs` — "assigned technician can only progress allowed fields"
- **AC-8.3** Other Technicians have no access. Test: `work_order_test.dart` — "a technician who is not the assignee gets no actions"; `rules.test.mjs` — "work order queries: technician own"
- **AC-8.4** The Operator sees only a summary of the linked work. Test: `work_order_test.dart` — "operator sees a limited summary of the linked work order"
- **AC-8.5** Cancelling keeps the record. Test: `work_order_test.dart` — "cancel needs confirmation and keeps the record"

## Outputs
`lib/features/work_orders/`, `test/features/work_orders/work_order_test.dart`.
