# Prompt 16 — UI/UX redesign and new logo

This prompt was used after P15 to redesign the delivered application; it is not part of the P01–P13 build order. The sections "Original prompt" and "Follow-up prompts" are the text given to Claude Code. The other sections were added after implementation.

## Objective
Give FactoryCare a consistent, modern industrial CMMS appearance without changing Firebase integration, Security Rules, database schema or role permissions.

## Read
`CLAUDE.md`, `factorycare/prompts/Screen/Design.md`, `factorycare/prompts/Screen/Navigation.md`, `factorycare/pubspec.yaml`, the theme and shared widget files under `factorycare/lib/`.

## Original prompt
```text
You are now the UI/UX design consultant for FactoryCare, an existing Flutter-based industrial maintenance management application.
Your task is to help me transform the current interface into a professional, modern and polished industrial CMMS application.
Project context

* Flutter / Dart
* Android application
* Material 3
* Firebase Authentication
* Cloud Firestore
* Riverpod and GoRouter
* Four roles: Admin, Maintenance Manager, Technician and Operator
* 23 existing screens and 8 functional modules
* Turkish language
* Firebase Spark plan

First, inspect only these files:

1. `CLAUDE.md`
2. `docs/05-ui-ux-guidelines.md`
3. `docs/07-navigation-and-screen-flow.md`
4. `pubspec.yaml`
5. Main theme and shared widget files under `lib/`

Do not read the entire documentation or entire codebase.
If you need to understand a particular screen, inspect only its relevant Dart files.
Your role
Act as a senior mobile UI/UX designer specializing in industrial software, CMMS applications and modern Flutter interfaces.
I want you to:

* Evaluate the existing visual design.
* Identify outdated or inconsistent UI elements.
* Suggest modern layouts and visual improvements.
* Recommend professional color palettes and typography.
* Improve dashboard presentation.
* Suggest better cards, lists, forms, navigation and detail screens.
* Make the application visually consistent across all four roles.
* Keep the interface practical for factory workers using Android phones.

Design direction
Aim for a premium industrial software appearance:

* Modern and clean Material 3 design.
* Professional navy, blue and orange color palette.
* Clear typography and visual hierarchy.
* Consistent spacing, cards, buttons and status indicators.
* Subtle animations and micro-interactions.
* Excellent readability and usability.
* Turkish character support.
* Responsive layouts for different Android screen sizes.

Avoid excessive gradients, unnecessary decoration, oversized cards and flashy animations.
How we will work
Do not modify any code yet.
First, give me:

1. Your assessment of the current interface.
2. The five most important visual improvements.
3. A proposed design system.
4. Screen-by-screen improvement recommendations.
5. Examples of modern UI patterns that would suit FactoryCare.

When presenting suggestions, explain what should change, why it would improve the application and which existing screen files are relevant.
Wait for my approval before implementing anything.
Preserve all existing functionality, Firebase integration, security rules, database schemas and role permissions.
Avoid unnecessary dependencies and paid services.
Keep your responses practical, concise and focused on visual quality.
```

## Follow-up prompts
Given in this order after the assessment. The local folder of the logo file is left out.

```text
Start phase 1
Theme, new palette and doc update, shared record card, status badge
```

```text
Bu adımları sırayla uygulayın, ardından durun:
2. Dashboard by urgency, and hide the technician's empty "Arızalar" tab
3. Lists and filters
4. Detail screens and forms
5. Login screens and a new launcher icon
```

```text
"FactoryCare-logo.webp" This image will serve as the logo. Within the application, the app emblem—which appears alongside the text "FactoryCare"—will consist solely of the shape itself. Please verify that no remnants of the old logo remain anywhere within the application.
```

```text
Replace the icon
```

```text
uygulama içindeki "makine" sembolünü eski haline getir. Giriş yap ve kayıt ol ekranlarını da sohbetin başındaki haline getir sadece logo şuanki güncel logo olarak kalsın.
```

"Replace the icon" asked for a different "Makineler" symbol; the last prompt reverted it. It also reverted the login and registration layout from phase 5.

## Result
- **Design system:** navy, blue and orange palette, themed Material components, shared `RecordCard` and `StatusBadge`.
- **Dashboard and navigation:** role shortcut, urgent metrics first; no "Arızalar" menu entry for Technicians. The route and its permissions are unchanged.
- **Lists:** filter buttons with bottom sheets, recent dates in words, overdue badge.
- **Detail screens and forms:** lifecycle steps, fixed main actions, form sections, history timeline.
- **Brand:** the emblem without text in the app and as the app icon on every platform. Login, registration and password reset keep their earlier layout with the new emblem.

## Acceptance criteria (added after implementation)
- **AC-16.1** The theme uses the documented palette. Test: `core_test.dart` — "uses the documented palette"
- **AC-16.2** Technicians have no "Arızalar" entry in the bottom bar or drawer. Test: `shell_test.dart` — "technician: work orders in bar; operations in drawer; no admin"
- **AC-16.3** The dashboard shows each role only its own metrics, and each card opens the matching list. Test: `dashboard_test.dart` — "admin: six real-data cards with counts", "technician: assigned work, plans, own records; no faults", "cards open the matching list or filter"
- **AC-16.4** Filters chosen in the bottom sheet limit the list. Test: `fault_test.dart` — "manager sees all reports and can filter by priority"; `machine_test.dart` — "shows machines with location, status and filters by status"
- **AC-16.5** The assigned Technician starts and completes work with the fixed action, and a missing summary is reported. Test: `work_order_test.dart` — "assigned technician starts then completes with a summary"
- **AC-16.6** Screens fit a small phone with large text. Test: `dashboard_test.dart` — "fits a small phone with large text for every role"; `shell_test.dart` — "auth screens and state views fit a small phone"
- **AC-16.7** No old logo remains and the emblem carries no text. Checked in rendered images; no automated test.

## Known limits
Not run on a phone or emulator, and the integration tests were not run again. The summary tiles proposed for Reports and a "recent records" list on the dashboard were not built. The "Makineler" symbol is still the outline robot arm, which resembles the old emblem.

## Outputs
`factorycare/lib/app/app_theme.dart`; `record_card.dart`, `status_badge.dart`, `filter_menu.dart`, `detail_widgets.dart`, `initials_avatar.dart` and `brand.dart` in `factorycare/lib/core/widgets/`; screens under `factorycare/lib/features/`; `factorycare/assets/images/emblem.png`; platform app icons; `factorycare/prompts/Screen/Design.md`, `factorycare/prompts/Screen/Navigation.md`. Commit `9459bc3`.
