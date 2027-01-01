# Prompt 12 — Basic operational reporting

## Objective
Implement focused, role-scoped operational summaries and filters.

## Read
`CLAUDE.md`, `docs/03-technical-architecture.md`, `docs/04-database-design.md`, `docs/05-ui-ux-guidelines.md`, `docs/06-authentication-authorization.md`, `docs/07-navigation-and-screen-flow.md`, `docs/modules/user-role-management-reporting.md`.

## Scope
Inspect dashboard and list implementations; reuse existing providers/widgets and preserve unrelated behavior. Implement screen 22 using Firestore records from `machines`, `fault_reports`, `work_orders`, `maintenance_plans`, and `maintenance_records`. Admin/Manager see authorized operations; Technician sees assigned work summary; Operator only own fault context as specified.

## Rules and errors
Apply date/status filters in bounded, indexed queries; never load unauthorized data then filter client-side. Show empty state distinctly from query failure. Handle missing composite index, permission, network and quota limits with Turkish messages. Keep Spark usage practical through pagination and limited reads.

## Tests and acceptance
Test date/status filters, role data scope, empty range, query failure, navigation to detail, and correct aggregation source. Accept simple cards/lists and no export or analytics dependency.

## Out of scope and report
No web dashboard, CSV/PDF export, forecasting, advanced analytics or extra collection. Report changed files, tests/checks and results, remaining issues.

## Acceptance criteria (added after implementation)
- **AC-12.1** Period and status filters work; an empty range is not an error. Test: `reporting_test.dart` — "counts by status come from the period", "status filter narrows the list without recounting", "empty range is an empty state, not an error"
- **AC-12.2** Technician and Operator see and query only their own scope. Test: `reporting_test.dart` — "technician sees and queries only own work", "operator sees and queries only own faults"; `rules.test.mjs` — "report queries: scoped count and list per role"
- **AC-12.3** A failed query shows an error, never zero. Test: `reporting_test.dart` — "failures show errors, never zero; retry recovers"
- **AC-12.4** Each section reads its own collection and records open their detail. Test: `reporting_test.dart` — "each section reads its own collection", "records open their detail; Back keeps the filters"

## Outputs
`lib/features/reporting/`, `test/features/reporting/reporting_test.dart`.
