# Prompt 09 — Maintenance plans and records

## Objective
Implement planned maintenance and durable completion history linked to machines and work orders.

## Read
`CLAUDE.md`, `docs/03-technical-architecture.md`, `docs/04-database-design.md`, `factorycare/prompts/Screen/Design.md`, `factorycare/prompts/Security/`, `factorycare/prompts/Screen/Navigation.md`, `factorycare/prompts/Rules/`, `factorycare/prompts/Modules/Maintenance/`.

## Scope
Inspect existing work-order and machine flows; preserve them. Implement screens 18–19 with `maintenance_plans`, `maintenance_records`, `machines`, `work_orders`, and links to inventory. Manager/Admin manage plan state/interval/next date; Manager or assigned Technician records completed maintenance.

## Authorization and errors
Rules restrict plan writes and technician record creation to assigned work. Validate positive interval, existing machine, dates, summary and allowed references. History records are append-oriented and not deleted. If part use is included, coordinate its stock transaction; never record completion if required atomic operation failed. Show Turkish loading, empty, validation, permission, stale-work and transaction errors.

## Tests and acceptance
Test plan create/pause/retire, record from valid work, denied unauthorized technician, preserved history and due-date update. Accept one record per completed maintenance event and no cron/auto work-order generation.

## Out of scope and report
No scheduler service, complex approval workflow, Storage or extra collection. Report changed files, tests/checks and results, remaining issues.

## Acceptance criteria (added after implementation)
- **AC-9.1** Plans can be created, paused and retired; history is kept. Test: `maintenance_test.dart` — "creates an active plan", "pause, resume and retire (with confirmation); history is kept"
- **AC-9.2** Completing planned maintenance moves the due date forward. Test: `maintenance_test.dart` — "creates one record and moves the plan due date forward"
- **AC-9.3** Each work order has at most one maintenance record. Test: `maintenance_test.dart` — "a second record for the same work order is refused"; `rules.test.mjs` — "maintenance records: technician only for assigned completed work; one per work order"
- **AC-9.4** An unassigned Technician is denied. Test: `maintenance_test.dart` — "an unassigned technician is denied"
- **AC-9.5** History cannot be edited or deleted. Test: `maintenance_test.dart` — "history has no edit or delete controls"

## Outputs
`lib/features/maintenance/`, `test/features/maintenance/maintenance_test.dart`.
