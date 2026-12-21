# Prompt 07 — Fault reporting and triage

## Objective
Implement operator fault submission, scoped lists/details, and manager triage.

## Read
`CLAUDE.md`, `docs/03-technical-architecture.md`, `docs/04-database-design.md`, `docs/05-ui-ux-guidelines.md`, `docs/06-authentication-authorization.md`, `docs/07-navigation-and-screen-flow.md`, `docs/08-business-rules.md`, `docs/modules/fault-management.md`.

## Scope
Inspect current fault/machine work and preserve unrelated features. Implement screens 13–15 with `fault_reports`, `machines`, `users`, and link target `work_orders`. Operator creates a report for an existing machine and tracks only own records. Manager/Admin triage and may launch the documented work-order flow.

## Rules and errors
Reporter UID comes from Auth; operator cannot set status/owner or read another user’s report. Validate title/description, priority and status enums. Rules enforce ownership/query scope. Preserve history by closing/cancelling, not deleting. Show Turkish loading, empty, permission, network, inactive-machine and validation states; prevent duplicate submit.

## Tests and acceptance
Test operator create and own read, foreign read denial, manager all-list/status update, and navigation to detail/work order. Accept when all paths use Firestore, not final mock data, and no attachments are offered.

## Out of scope and report
No photos, files, push notification, IoT, Cloud Storage or extra collection. Report changed files, tests/checks and outcomes, and remaining issues.
