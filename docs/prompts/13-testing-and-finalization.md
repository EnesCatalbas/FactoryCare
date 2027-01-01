# Prompt 13 — Integration tests and Android stabilization

## Objective
Review the complete MVP against traceability, secure Rules and Android flows; fix only verified MVP defects.

## Read
`CLAUDE.md`, `docs/02-functional-requirements.md`, `docs/04-database-design.md`, `docs/06-authentication-authorization.md`, `docs/07-navigation-and-screen-flow.md`, `docs/08-business-rules.md`, `docs/09-testing-strategy.md`, `docs/10-development-roadmap.md`, `docs/11-pdd-workflow.md`.

## Scope
Inspect git diff, current project and prior reports before changes. Run available unit/widget/Rules/integration tests and Android build or emulator smoke checks. Exercise register Operator → report fault → Manager work/assignment → Technician completion → maintenance/stock history. Verify all 23 destinations have loading/empty/error handling and all 15 collection names match the schema. Preserve unrelated files and avoid broad refactors.

## Security and errors
Prioritize privilege escalation, ownership, assigned technician, historical data and non-negative stock. Never weaken Rules to make a screen pass. Report missing Firebase project/emulator/configuration, quotas, index or device as a limitation; do not invent test success.

## Acceptance
Fix high-impact tested defects; all available checks pass or have explicit reason, Android target is reported, no extra collection/Storage/Blaze-only service is introduced, and docs/implementation discrepancies are listed.

## Out of scope and final report
No feature expansion, app redesign or unrelated rewrite. Report changed files, commands/checks and outcomes, remaining issues, untested cases and known academic exception.

## Acceptance criteria (added after implementation)
- **AC-13.1** The main flow works from registration to the maintenance record and reports. Test: `app_flow_test.dart` — "1. registration in the app creates an Operator", "7. assigned Technician completes the job in the app", "9. every role: dashboard and report queries pass the Rules"
- **AC-13.2** Every destination opens for its roles without an error. Test: `app_flow_test.dart` — "10. every destination opens for its roles without an error"
- **AC-13.3** Every query has its composite index. Test: `index_coverage_test.dart` — "every list, report and dashboard query has its composite index"
- **AC-13.4** Defects are fixed without weakening the Rules. Test: `rules.test.mjs` — "technician can check for a missing record of assigned work only"
- **AC-13.5** Checks that were not run are listed. Check: `docs/09-testing-strategy.md`, `docs/firebase-setup.md` §5

## Outputs
`integration_test/app_flow_test.dart`, `test_driver/integration_test.dart`, `test/core/index_coverage_test.dart`, `lib/shared/firebase/app_transaction.dart`.
