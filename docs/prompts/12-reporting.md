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
