# FactoryCare — Project Guide

FactoryCare is a 14-day university Android app for factory maintenance and breakdown management. This folder (`factorycare/`) holds the Flutter app together with its specification: `docs/` and `prompts/`. Run commands and read paths relative to it.

## Stack and structure
- Flutter/Dart, Firebase Authentication, Cloud Firestore, Riverpod, GoRouter, Material 3; Android is the delivery target.
- Keep the app feature-first (`lib/app`, `lib/core`, `lib/features`, `lib/shared`) and use small repositories/services. Do not add layers, code generation, or packages without a documented need.
- English identifiers and Firestore names; Turkish user-facing text. Specifications and prompts are Turkish; the old-version prompts in `prompts/Original/` are English.
- Topic specifications live in `prompts/`: `Security/`, `Modules/<Module>/base.txt` and `authz.txt`, `Screen/`, `Rules/`. They hold the `P-x.y` prompts and `AC-x.y` criteria; the first development prompts (P01–P18) are kept in `Original/` as history only; do not use them for new work. Project documents stay in `docs/`.

## Rules for every task
- Read `docs/README.md`, then only the relevant specification and prompt files. Follow `prompts/Security/Authorization.md` for all security decisions and `docs/04-database-design.md` for the schema.
- Inspect the current project before edits. Preserve working behavior and do not rewrite unrelated modules or documentation.
- Enforce authorization in Firestore Security Rules; UI visibility is not security. Public registration always creates an Operator. A user cannot change their own role.
- MVP is Spark-compatible: Authentication and Firestore only. No Storage, Cloud Functions, Blaze-only service, or extra Firestore collection. The only upload is fault photos (at most 3 per fault, shrunk on the phone, stored in `fault_reports/{id}/photos`); no other file or photo field.
- Validate inputs and handle loading, empty, success, and error states. A test that verifies an acceptance criterion starts its name with that `AC-x.y` code. Test changed behavior and report changed files, tests run, and remaining issues.
- If a requirement changes, update the relevant specification and traceability references before or with implementation. Do not claim planned functionality is implemented.
