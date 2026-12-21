# Prompt 09 — Maintenance plans and records

## Objective
Implement planned maintenance and durable completion history linked to machines and work orders.

## Read
`CLAUDE.md`, `docs/03-technical-architecture.md`, `docs/04-database-design.md`, `docs/05-ui-ux-guidelines.md`, `docs/06-authentication-authorization.md`, `docs/07-navigation-and-screen-flow.md`, `docs/08-business-rules.md`, `docs/modules/maintenance-management.md`.

## Scope
Inspect existing work-order and machine flows; preserve them. Implement screens 18–19 with `maintenance_plans`, `maintenance_records`, `machines`, `work_orders`, and links to inventory. Manager/Admin manage plan state/interval/next date; Manager or assigned Technician records completed maintenance.

## Authorization and errors
Rules restrict plan writes and technician record creation to assigned work. Validate positive interval, existing machine, dates, summary and allowed references. History records are append-oriented and not deleted. If part use is included, coordinate its stock transaction; never record completion if required atomic operation failed. Show Turkish loading, empty, validation, permission, stale-work and transaction errors.

## Tests and acceptance
Test plan create/pause/retire, record from valid work, denied unauthorized technician, preserved history and due-date update. Accept one record per completed maintenance event and no cron/auto work-order generation.

## Out of scope and report
No scheduler service, complex approval workflow, Storage or extra collection. Report changed files, tests/checks and results, remaining issues.
