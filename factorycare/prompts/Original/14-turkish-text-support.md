# Prompt 14 — Turkish text support (corrective)

This prompt was used after P13 to fix a defect; it is not part of the P01–P13 build order. The section "Original prompt" is the text given to Claude Code. The other sections were added after implementation.

## Objective
Find and fix the cause of incorrectly displayed Turkish characters without changing business logic, schema, roles or Rules.

## Read
`CLAUDE.md`, `factorycare/prompts/Screen/Design.md`, `docs/firebase-setup.md` (section 3).

## Original prompt
```text
Investigate and fix Turkish character rendering and encoding issues throughout the FactoryCare Flutter application.
Follow `CLAUDE.md` and relevant documentation.
Requirements:

* Ensure all Turkish characters render correctly: ç, Ç, ğ, Ğ, ı, İ, ö, Ö, ş, Ş, ü, Ü.
* Inspect the Flutter theme, Material 3 typography, font configuration and Android font support.
* Check source file encoding and ensure UTF-8 is used consistently.
* Inspect Turkish text displayed in all screens, dialogs, buttons, forms, validation messages, notifications and error messages.
* Check Firestore read/write operations to ensure Turkish text is stored and retrieved without corruption.
* Check for incorrect character conversions, hardcoded substitutions, ASCII fallbacks or encoding issues.
* Use a suitable font with complete Turkish character coverage if the current font is insufficient.
* Preserve the existing industrial UI design and typography hierarchy.
* Do not change business logic, database schemas, user roles, Firebase security rules or existing functionality unless strictly necessary.

Test all Turkish characters across the application, including text entered by users and text retrieved from Firestore.
Run `flutter analyze`, the full Flutter test suite and `flutter build apk --debug`. Fix any issues introduced by the changes.
Preserve all existing P01–P13 functionality.
Do not deploy Firebase rules or indexes. Do not commit or push automatically.
At the end, report:

* Root cause of the Turkish character issue.
* Files changed.
* Fixes implemented.
* Test results.
* Whether the issue was verified on an Android emulator.

Avoid unrelated changes and unnecessary documentation reads.
```

## Finding
The app had no locale, so Flutter shaped text as English: Roboto joined "fi" without the dot of the i, and Material dialogs were in English. Search also ignored the Turkish ı/I and i/İ pairs. Font coverage, file encoding and Firestore storage were correct; the font was not changed.

## Acceptance criteria (added after implementation)
- **AC-14.1** All twelve letters are displayed and "fi" keeps the dot of the i. Test: `turkish_text_test.dart` — "letters in every text style of the theme"
- **AC-14.2** Turkish text typed in the app is stored in Firestore and displayed unchanged. Test: `turkish_text_test.dart` — "typed text reaches Firestore and the screens unchanged"
- **AC-14.3** Search follows Turkish upper and lower case and still finds ASCII names. Test: `turkish_text_test.dart` — "machine search follows Turkish upper and lower case"; `turkish_test.dart` — "search ignores case for Turkish and for ASCII brand names"
- **AC-14.4** The app and its Material dialogs use Turkish. Test: `turkish_test.dart` — "the whole app runs in the Turkish locale"; `turkish_text_test.dart` — "date picker is Turkish"
- **AC-14.5** Source files are valid UTF-8 without corrupted letters. Test: `turkish_test.dart` — "source files are valid UTF-8 without BOM or corrupted letters"

## Known limits
Lists are ordered by Firestore, not by the Turkish alphabet (Ç and Ş come after Z). Not tested: a real Turkish keyboard, a physical phone and the live Firebase project.

## Outputs
`lib/core/text/turkish.dart`, `lib/app/app.dart`, `lib/app/firebase_startup.dart`, `pubspec.yaml`, `test/core/turkish_test.dart`, `integration_test/turkish_text_test.dart`; search in `lib/features/machines/`, `lib/features/inventory/` and `lib/features/users/`.
