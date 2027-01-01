# Prompt 11 — Admin user and role management

## Objective
Implement Admin-only user administration and the fixed four-role/permission catalogue.

## Read
`CLAUDE.md`, `docs/04-database-design.md`, `docs/06-authentication-authorization.md`, `docs/07-navigation-and-screen-flow.md`, `docs/modules/user-role-management-reporting.md`.

## Scope
Inspect current auth and preserve it. Implement screens 7–9 using `users`, `roles`, `permissions`. Admin can inspect/edit allowed profile fields, assign one of exactly four roles, deactivate users, and maintain definitions. Manager gets only the necessary active Technician chooser for assigning work; no account or role administration.

## Security and errors
Rules must enforce Admin-only role writes and deny self-role changes. A Manager’s assignment lookup exposes only necessary technician data. Seed missing role definitions with fixed IDs, without granting fallback privilege. Do not delete users/roles with operational history. Show Turkish loading/empty/permission/duplicate or stale-user errors.

## Tests and acceptance
Test Admin role assignment/deactivation, Manager denial, self-role denial, four-role invariant, and work-assignment chooser. Accept role data does not become a client-side authorization source; Rules remain authoritative.

## Out of scope and report
No custom role designer, fifth role, public privileged registration, Cloud Functions or unrelated reports. Report changed files, tests/checks and results, remaining issues.

## Acceptance criteria (added after implementation)
- **AC-11.1** An Admin assigns roles and deactivates users. Test: `users_test.dart` — "admin assigns a role after confirmation", "admin deactivates a user; history is untouched"
- **AC-11.2** A Manager has no user administration. Test: `users_test.dart` — "a manager is denied and never queries users"; `rules.test.mjs` — "user administration: Admin assigns roles and deactivates; others and self are denied"
- **AC-11.3** Nobody changes the own role, not even an Admin. Test: `users_test.dart` — "an admin cannot change their own role or status"; `rules.test.mjs` — "manager cannot change roles; admin can change others but not own role"
- **AC-11.4** There are exactly four fixed roles. Test: `users_test.dart` — "exactly four fixed roles, all system roles with permissions"; `rules.test.mjs` — "roles: exactly four fixed roles"
- **AC-11.5** A Manager chooses from active Technicians only. Test: `users_test.dart` — "a manager picks from active technicians only, without user admin"; `rules.test.mjs` — "manager assignment chooser sees only active technicians"

## Outputs
`lib/features/users/`, `test/features/users/users_test.dart`.
