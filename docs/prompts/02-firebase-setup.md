# Prompt 02 — Configure Firebase foundations and security baseline

## Objective
Connect the existing Android Flutter app to Firebase Authentication and Cloud Firestore under the Spark-compatible MVP boundary.

## Read
`CLAUDE.md`, `docs/01-project-overview.md`, `docs/03-technical-architecture.md`, `docs/04-database-design.md`, `docs/06-authentication-authorization.md`, `docs/10-development-roadmap.md`.

## Scope
Inspect project and Firebase setup before editing; preserve working files. Configure initialization using owner-provided Firebase Android configuration and minimal dependencies only if absent. Establish Firestore access foundations for the documented collections and deny-by-default rules. Models: no new schema beyond the 15 in `04`; screens: startup only. Do not create credentials or claim a live project exists. Document manual Console steps for the student.

## Rules and failures
Rules must enforce the role matrix, active user and ownership; public create is constrained to the same Auth UID and Operator role. Keep all other unmatched reads/writes denied. Do not enable or configure Storage, Cloud Functions, or any Blaze-only resource. Surface initialization/network errors without silently falling back to mock data.

## Testing and acceptance
Check Firebase initialization path, static/analyzer state, and Rules syntax/tests where emulator/tooling is available. Verify unauthorized-by-default and Operator-only self-registration behavior; note anything blocked by missing project credentials. Accept when Auth/Firestore hooks are ready, Spark constraints documented, and no Storage references/configuration or extra collection was introduced.

## Out of scope and report
No business UI, seed admin from client, production secrets, uploads, or Blaze upgrade. Report changed files, tests/checks with outcomes, manual prerequisites, and remaining issues.

## Acceptance criteria (added after implementation)
- **AC-2.1** A failed Firebase start is visible and can be retried. Test: `widget_test.dart` — "shows visible error and retries when Firebase init fails"
- **AC-2.2** Access is denied by default, also for unknown collections. Test: `rules.test.mjs` — "unauthenticated users cannot read or write anything", "authenticated user without a profile is denied"
- **AC-2.3** Self-registration can only create an active Operator with the own UID. Test: `rules.test.mjs` — "public registration creates only an active Operator with own UID", "registration rejects privileged roles"
- **AC-2.4** Exactly the 15 documented top-level collections exist (plus the later `photos` subcollection). Test: `widget_test.dart` — "exactly 15 collections and 4 roles are defined"; `index_coverage_test.dart` — "Security Rules match exactly the documented collections"

## Outputs
`firestore.rules`, `firestore.indexes.json`, `firebase.json`, `lib/app/firebase_startup.dart`, `lib/shared/firebase/firestore_collections.dart`, `firestore-tests/`.
