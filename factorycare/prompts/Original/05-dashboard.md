# Prompt 05 — Role-aware dashboard

## Objective
Implement the real-data operational dashboard and navigation shortcuts.

## Read
`CLAUDE.md`, `docs/03-technical-architecture.md`, `docs/04-database-design.md`, `factorycare/prompts/Screen/Design.md`, `factorycare/prompts/Security/`, `factorycare/prompts/Screen/Navigation.md`, `factorycare/prompts/Modules/Dashboard/`.

## Scope
Inspect the current dashboard and preserve existing working modules. Implement screen 5 with counts for machines, active faults, open work orders, pending plans, completed maintenance and critical faults using `machines`, `fault_reports`, `work_orders`, `maintenance_plans`, `maintenance_records`. Keep queries limited, role scoped, indexed and paginated where applicable; cards navigate to the corresponding list/filter.

## Authorization and errors
Admin/Manager see permitted operations, Technician assigned-work scope, Operator own faults and allowed machine information. Rules remain authoritative; never query all records then hide them in UI. Provide Turkish loading/zero/empty/error/retry states; distinguish a failed count from zero. No mock source in the delivered screen.

## Tests and acceptance
Check each role’s visible metrics, real Firestore data, empty/error states and shortcut destinations. Accept all six indicators and no broad listener/query that exceeds Spark-conscious usage.

## Out of scope and report
No analytics service, chart package, push notifications, Storage or new collection. Report changed files, checks/tests and outcomes, remaining issues.

## Acceptance criteria (added after implementation)
- **AC-5.1** Admin and Manager see all six indicators. Test: `dashboard_test.dart` — "admin: six real-data cards with counts"
- **AC-5.2** Operator and Technician counts are limited to their own scope. Test: `dashboard_test.dart` — "operator sees machines and own faults only", "technician sees assigned-work scope and no fault metrics"; `rules.test.mjs` — "P05 dashboard count queries"
- **AC-5.3** A failed count is shown as an error, never as zero. Test: `dashboard_test.dart` — "a failed count is an error, never zero"
- **AC-5.4** Cards open the matching list or filter. Test: `dashboard_test.dart` — "cards open the matching list or filter"

## Outputs
`lib/features/dashboard/`, `test/features/dashboard/dashboard_test.dart`.
