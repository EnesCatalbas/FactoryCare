# Prompt 08 — Work orders and technician assignment

## Objective
Implement manager work-order creation/assignment and technician execution with server-enforced scope.

## Read
`CLAUDE.md`, `docs/03-technical-architecture.md`, `docs/04-database-design.md`, `docs/05-ui-ux-guidelines.md`, `docs/06-authentication-authorization.md`, `docs/07-navigation-and-screen-flow.md`, `docs/08-business-rules.md`, `docs/modules/work-order-management.md`.

## Scope
Inspect project and preserve fault, machine, auth and unrelated behavior. Implement screens 16–17 using `work_orders`, `fault_reports`, `machines`, `users`. Manager/Admin create and assign an active Technician; Technician sees and updates only assigned work. Maintain linked source fault and machine snapshots.

## Authorization and errors
Rules enforce assignee read/update and restrict changed fields; a role-based UI alone is insufficient. Apply `open → assigned → in_progress → completed` and allowed cancellation. Completion requires timestamp and summary. Handle unassigned/disabled technician, stale status, permission, network and validation errors in Turkish; don’t overwrite concurrent manager changes silently.

## Tests and acceptance
Test creation from fault, assignment, assigned technician progression, non-assignee denial, operator’s linked summary, required completion summary and cancellation. Accept no physical deletion of operational work history.

## Out of scope and report
No SLA engine, approval chain, automated dispatch, notifications platform, or extra collection. Report changed files, tests/checks and outcomes, remaining issues.
