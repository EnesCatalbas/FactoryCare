# Prompt 04 — Core architecture, routes, theme, and shared states

## Objective
Add only the small shared Flutter foundation needed for the documented feature modules.

## Read
`CLAUDE.md`, `docs/03-technical-architecture.md`, `factorycare/prompts/Screen/Design.md`, `factorycare/prompts/Security/`, `factorycare/prompts/Screen/Navigation.md`, `docs/11-pdd-workflow.md`.

## Scope
Inspect existing files and git diff before change; preserve working Auth and unrelated code. Organize only necessary app/core/shared pieces; wire Riverpod, GoRouter, Material 3 theme, typed user-facing errors, common loading/empty/error/success widgets and role-aware navigation shell. Collections/models: no new business schema; consume the existing `users` profile only for session routing. Do not implement business repositories or duplicate per-feature layers. Screens include route placeholders only where needed for navigation identity.

## Authorization and errors
Route visibility follows the four role definitions, but no route guard substitutes for Firestore Rules. Handle auth/profile loading before routing and safely redirect signed-out/disabled sessions. Shared error states must not mask permission errors or show write success on failure.

## Tests and acceptance
Test signed-in/out route behavior, role-specific destinations, state widgets and small Android layout. Accept when the feature-first structure is clear, dependencies remain minimal, existing auth works, and documented screens can be added without rewriting app root.

## Out of scope and report
No code generation, DI framework, analytics, Storage, extra packages without justification or unrelated module implementation. Report changed files, checks/tests and outcomes, remaining issues.

## Acceptance criteria (added after implementation)
- **AC-4.1** Signed-out users never reach protected routes. Test: `shell_test.dart` — "signed-out deep link goes to Login, never to protected content"
- **AC-4.2** Each role sees only its own destinations. Test: `core_test.dart` — "operator sees only dashboard, machines, faults and own reports", "manager cannot manage users or roles", "admin sees everything"
- **AC-4.3** Permission errors are not masked and a failed write never shows success. Test: `core_test.dart` — "permission errors are never masked as other kinds", "runWithFeedback never shows success when the write fails"
- **AC-4.4** The shell fits a small Android screen with large text. Test: `shell_test.dart` — "shell, drawer and placeholders do not overflow for $role"

## Outputs
`lib/app/app_shell.dart`, `lib/app/app_theme.dart`, `lib/core/`, `test/app/shell_test.dart`, `test/core/core_test.dart`.
