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
