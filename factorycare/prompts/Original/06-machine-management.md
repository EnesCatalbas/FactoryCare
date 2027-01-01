# Prompt 06 — Machine management

## Objective
Implement machine list, detail, create/edit, and deactivation using the documented organizational references.

## Read
`CLAUDE.md`, `docs/03-technical-architecture.md`, `docs/04-database-design.md`, `factorycare/prompts/Screen/Design.md`, `factorycare/prompts/Security/`, `factorycare/prompts/Screen/Navigation.md`, `factorycare/prompts/Rules/`, `factorycare/prompts/Modules/Machine/`.

## Scope
Inspect current project and preserve unrelated/Auth/dashboard functionality. Implement screens 10–12 and only needed models/providers/repository using `factories`, `departments`, `production_lines`, `machine_categories`, `machines`. Admin/Manager manage reference and machine records; each role reads only machine records permitted by its access policy.

## Rules and errors
Validate required name/code, unique code, existing line/category and valid status. A line belongs to a factory; do not delete referenced machines—deactivate. Firestore Rules enforce writes and access, not button visibility. Show Turkish loading, empty, validation, duplicate, missing-reference, permission and network states; do not fake save success.

## Tests and acceptance
Test list/detail navigation, filters, valid create/edit, duplicate code/reference rejection, role denial, and referenced-machine deactivation. Accept when screen 11 presents relevant history links and no file/image field is added.

## Out of scope and report
No uploads, IoT, analytics, new collection or unrelated CRUD. Report changed files, checks/tests performed and results, remaining issues.

## Acceptance criteria (added after implementation)
- **AC-6.1** A valid machine is saved and its detail opens. Test: `machine_test.dart` — "valid create saves normalized data and opens detail"
- **AC-6.2** A duplicate code or a missing reference is rejected. Test: `machine_test.dart` — "duplicate code is rejected next to the field", "a line removed meanwhile is reported as missing reference"
- **AC-6.3** Only Admin and Manager write machines. Test: `machine_test.dart` — "operator cannot open the create screen"; `rules.test.mjs` — "machines: all active users read, only Admin/Manager write"
- **AC-6.4** Machines are deactivated, not deleted. Test: `machine_test.dart` — "deactivation needs confirmation and updates status"; `rules.test.mjs` — "machines: status enum, optional fields and deactivation"
- **AC-6.5** Detail links to history; there is no file or image field. Test: `machine_test.dart` — "manager sees related links for work and plans too", "form has no file or image field"

## Outputs
`lib/features/machines/`, `test/features/machines/machine_test.dart`.
