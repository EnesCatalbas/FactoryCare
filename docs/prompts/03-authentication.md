# Prompt 03 — Authentication and profile

## Objective
Implement email/password registration, login, logout, reset, user profile, and safe session routing.

## Read
`CLAUDE.md`, `docs/03-technical-architecture.md`, `docs/04-database-design.md`, `docs/06-authentication-authorization.md`, `docs/07-navigation-and-screen-flow.md`, `docs/08-business-rules.md`, `docs/modules/authentication-profile.md`.

## Scope
Inspect the existing app and preserve unrelated behavior. Implement only Auth/profile models, repository/provider, routes and screens 1–4, 6, 23. Use Firebase Auth and `users`/`roles`; profile UID equals Auth UID. Do not add a role picker to registration. Every public account receives Operator via a Firestore write accepted only by Rules.

## Security and errors
Self-update is limited to documented profile fields; never allow the user to edit role/status or another profile. Gate protected routes on Auth and active profile state. Show Turkish loading, empty/missing-profile, permission/network and credential errors; reset response must not expose whether an account exists. Never substitute mock data for final Auth/profile source.

## Tests and acceptance
Test register/login/logout/reset, duplicate/invalid credential handling, missing/disabled profile routing, Operator-only create and denied self-role escalation. Accept when navigation and profile state match docs and failures do not grant access.

## Out of scope and report
No social login, MFA, Cloud Functions, extra collections or unrelated screens. Report modified files, tests run/results, and remaining issues.
