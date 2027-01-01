# Prompt 15 — Demo data seeding

This prompt was used after P14 to prepare the presentation; it is not part of the P01–P13 build order. The sections up to "Out of scope and report" are the prompt given to Claude Code, rearranged into the project template; the document list under "Read" was completed during this conversion. The last three sections were added after implementation.

## Objective
Populate FactoryCare with realistic, interconnected Turkish demo data for a textile factory, using a safe and repeatable seeding mechanism, so that the application is ready for demonstration.

## Read
`CLAUDE.md`, `docs/04-database-design.md`, `docs/06-authentication-authorization.md`, `docs/08-business-rules.md`, `docs/09-testing-strategy.md`. Avoid unnecessary documentation reads.

## Scope
First inspect the existing models, repositories, Firestore Rules and application workflows. Use only the existing collections, document structures, enums and business rules.

Create:
- 1 textile factory with relevant departments and 4–5 production lines, such as spinning, weaving, dyeing and garment production.
- Machine categories and 12–15 realistic industrial machines distributed across the lines.
- 1 Maintenance Manager, 3 Technicians and 3 Operators.
- Several fault reports with different priorities and statuses, including open, in-progress, resolved and closed where the rules permit.
- 5–7 work orders with different statuses, assigned to different technicians.
- 2–3 maintenance plans and a few completed maintenance records.
- 1–2 warehouses and 8–10 spare parts with realistic initial balances and stock movement history.

Data quality:
- Use Turkish names and descriptions with realistic textile terminology.
- Keep all references and timestamps valid, and stock balances mathematically consistent with the movements.
- Demonstrate different workflows and dashboard/report statistics. All statistics must come from actual Firestore records, never from fake or hardcoded values.

Seeding mechanism:
- Prefer an Admin-authorized flow or a secure development-only script compatible with the project.
- Prevent duplicates on repeated runs with deterministic document IDs or another reliable strategy.
- Keep seeding separate from normal application startup and make clear which records are demo data.

## Authorization, rules and errors
- Respect Firestore Security Rules; do not weaken them to make seeding easier.
- Never overwrite or delete existing real user data.
- Do not create or modify Firebase Authentication users through insecure client-side shortcuts. Reuse existing users when possible; if more accounts are required, give clear instructions for creating them through Firebase Authentication and assigning their roles securely.
- Do not assign Admin privileges to ordinary accounts. Preserve the existing Admin account and role configuration.
- Do not expose passwords, service account credentials or private configuration.

## Tests and acceptance
After seeding, verify that:
- all expected records exist, and references between factories, lines, machines, users, faults, work orders, maintenance records and inventory are valid;
- dashboard cards and reports show values based on the seeded records;
- role-based visibility is still correct and technicians see their assigned work orders;
- inventory balances match the stock movement history.

Run `flutter analyze`, the full Flutter test suite and the relevant Firestore Rules tests, and build the debug APK. Preserve all existing P01–P14 functionality.

## Out of scope and report
No new collection, schema change or unrelated change. Do not deploy Firebase rules or indexes unless strictly necessary. Do not commit or push automatically.

Report the seeding approach, the number of records per collection, demo user setup instructions, how to run the seeding again safely, verification and test results, and remaining manual steps.

## Acceptance criteria (added after implementation)
Tests marked *emulator* are assertions of the single test "demo seeding is complete, repeatable and leaves other data alone" in `emulator-check.mjs`.
- **AC-15.1** All 88 records are created with valid references and matching stock balances. Test: *emulator* — `verify` reports no problem and the expected counts
- **AC-15.2** An interrupted run can be completed, and a second run writes nothing and keeps changes made during a demo. Test: *emulator*
- **AC-15.3** Existing records stay unchanged and every new record is marked as demo. Test: *emulator* — "every new record is marked as demo"
- **AC-15.4** Missing accounts, wrong passwords and wrong roles are named, and nothing is written with wrong roles. Test: *emulator* — "nothing is written with wrong roles"
- **AC-15.5** Each role sees its own scope of the demo data in the Android app. Test: `demo_data_test.dart` — "Manager sees the whole factory", "Technician sees the assigned work", "Operator sees only own faults", "the existing Admin sees the same operation"

## Known limits
Rules fix creation times to the server clock, so faults and work orders carry the date of the seeding day. Rules forbid deletion, so demo records can only be removed in the Firebase Console. Accounts are created and given roles by hand in the app. Usage, account setup and record counts are in `docs/demo-data.md`.

## Outputs
`firestore-tests/demo-seed/` (`data.mjs`, `seed.mjs`, `run.mjs`, `emulator-check.mjs`, `accounts.example.json`), `integration_test/demo_data_test.dart`, `docs/demo-data.md`. The read-only account check (`--check`) came from a follow-up request.
