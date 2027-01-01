# Prompt 01 — Inspect and prepare the existing project

## Objective
Prepare the existing Flutter starter for incremental FactoryCare work without creating a replacement project.

## Read
`CLAUDE.md`, `docs/README.md`, `docs/01-project-overview.md`, `docs/03-technical-architecture.md`, `docs/10-development-roadmap.md`.

## Instructions
First inspect the repository, current Flutter project, dependency manifest, Android target, git diff, and available tests. Report current state before editing. Preserve existing working behavior and modify only files needed for a minimal FactoryCare app identity and Android readiness. Do not rewrite the starter wholesale. Do not add a feature, Firebase configuration, credentials, or generated Firebase files. Relevant future collections/screens: none; this task is project setup only. Preserve product constraints: exactly four roles, Spark-compatible Auth/Firestore MVP, and no Storage. Keep application language Turkish, names English, and feature-first organization as documented. Do not add packages without a direct documented need.

## Authorization and error handling
Do not add permissive Firebase rules or assume that hiding routes is authorization. Keep startup failures visible and actionable; Firebase setup belongs to Prompt 02.

## Testing and acceptance
Run the existing available analysis/test or Android build check if the local toolchain supports it. Record unavailability instead of claiming success. Accept when the existing project remains intact, Android stays primary, no unrelated module was changed, and startup/build state is reported.

## Out of scope and report
No Firebase services, business screens, mock feature data, Storage, Blaze dependency, or package sweep. Finish with changed files, checks run and results, and remaining setup issues.

## Acceptance criteria (added after implementation)
- **AC-1.1** The existing starter is kept; app name and Android application ID identify FactoryCare. Check: `android/app/build.gradle.kts`, `AndroidManifest.xml`
- **AC-1.2** Android builds and no feature, Firebase file or package sweep is part of this step. Check: `flutter build apk --debug`, git diff of P01

## Outputs
`android/app/build.gradle.kts`, `android/app/src/main/AndroidManifest.xml`, `android/app/src/main/kotlin/com/enescatalbas/factorycare/MainActivity.kt`, `lib/main.dart`.
