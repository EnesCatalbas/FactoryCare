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
