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

## Acceptance criteria (added after implementation)
- **AC-3.1** Login, logout and wrong credentials behave as documented. Test: `widget_test.dart` — "login → dashboard → profile → logout → Login", "wrong password shows generic error and stays on Login"
- **AC-3.2** Registration has no role selection and always creates an Operator. Test: `widget_test.dart` — "has no role selection"; `session_test.dart` — "registration creates an active Operator and a ready session"
- **AC-3.3** Password reset never reveals whether an account exists. Test: `session_test.dart` — "password reset response never reveals whether the account exists"
- **AC-3.4** Missing or disabled profiles never reach protected screens. Test: `widget_test.dart` — "missing profile never reaches the dashboard", "disabled profile is blocked and can only sign out"
- **AC-3.5** Users cannot change their own role or status. Test: `widget_test.dart` — "saving updates the profile but never role or status"; `rules.test.mjs` — "users cannot change their own role, status, department or factory"

## Outputs
`lib/app/app.dart`, `lib/app/router.dart`, `lib/features/auth/`, `test/features/auth/`.
