# Prompt 07 — Fault reporting and triage

## Objective
Implement operator fault submission, scoped lists/details, and manager triage.

## Read
`CLAUDE.md`, `docs/03-technical-architecture.md`, `docs/04-database-design.md`, `factorycare/prompts/Screen/Design.md`, `factorycare/prompts/Security/`, `factorycare/prompts/Screen/Navigation.md`, `factorycare/prompts/Rules/`, `factorycare/prompts/Modules/Fault/`.

## Scope
Inspect current fault/machine work and preserve unrelated features. Implement screens 13–15 with `fault_reports`, `machines`, `users`, and link target `work_orders`. Operator creates a report for an existing machine and tracks only own records. Manager/Admin triage and may launch the documented work-order flow.

## Rules and errors
Reporter UID comes from Auth; operator cannot set status/owner or read another user’s report. Validate title/description, priority and status enums. Rules enforce ownership/query scope. Preserve history by closing/cancelling, not deleting. Show Turkish loading, empty, permission, network, inactive-machine and validation states; prevent duplicate submit.

## Tests and acceptance
Test operator create and own read, foreign read denial, manager all-list/status update, and navigation to detail/work order. Accept when all paths use Firestore, not final mock data, and no attachments are offered.

## Out of scope and report
No photos, files, push notification, IoT, Cloud Storage or extra collection. Report changed files, tests/checks and outcomes, and remaining issues.

## Acceptance criteria (added after implementation)
- **AC-7.1** An Operator creates a report under the own UID. Test: `fault_test.dart` — "operator creates a report owned by their uid"; `rules.test.mjs` — "operator creates own open fault only"
- **AC-7.2** An Operator cannot read reports of others. Test: `fault_test.dart` — "permission denied on a foreign report"; `rules.test.mjs` — "operator reads only own faults"
- **AC-7.3** A Manager sees all reports and triages them; resolving needs a summary. Test: `fault_test.dart` — "manager triages open to triaged and changes priority", "resolving requires a summary"; `rules.test.mjs` — "fault triage: transitions, summary requirement"
- **AC-7.4** A Manager can continue to the work order with the fault as source. Test: `fault_test.dart` — "manager navigates to the work-order flow with the fault as source"
- **AC-7.5** Double taps submit once. Photos were out of scope here; they were added later in P18 (FR-FAULT-002). Test: `fault_test.dart` — "double tap submits once"

## Outputs
`lib/features/faults/`, `test/features/faults/fault_test.dart`.
