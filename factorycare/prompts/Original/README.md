# FactoryCare – özgün promptlar

> **Özgün promptlar hakkında:** Uygulamanın temel iskeleti `prompts/Original/` klasöründeki promptlarla geliştirilmiştir. Projenin ilerleyen aşamalarındaki güncellemeler ve PDD formatına uyum için promptlar daha sonra Türkçe ve daha uygun bir formatta güncellenmiştir. Belirtilen yoldaki promptlar, geliştirme sürecinin geçmişini gösteren “eski versiyon” kaydıdır; mevcut PDD kapsamında değerlendirilmesine gerek yoktur.
>
> Güncel set: [`../README.md`](../README.md). Bu klasördeki promptların içinde geçen yollar eski klasör düzenine göredir (`docs/` ve `CLAUDE.md` artık `factorycare/` içindedir).

## Prompt Driven Development — FactoryCare prompts

Each feature was built from one numbered prompt in this folder, in order, P01 to P13. P14 (corrective), P15 (demo data), P16 (UI redesign), P17 (performance) and P18 (fault photos) were used after delivery. The working method is described in [11-pdd-workflow.md](../../docs/11-pdd-workflow.md).

## Method
1. **Specify** — requirements, schema, access and business rules are written in `docs/` first.
2. **Prompt** — one prompt per deliverable; it lists the documents to read instead of repeating them.
3. **Generate** — the prompt is given to the AI assistant, which inspects the project before editing.
4. **Verify** — `flutter analyze`, `flutter test`, Rules tests and an Android build.
5. **Trace** — the table below links prompt, code and tests; requirements are linked in [02-functional-requirements.md](../../docs/02-functional-requirements.md).

The prompts are not the only source of truth: schema is defined in `04`, access in `factorycare/prompts/Security/`, screens in `factorycare/prompts/Screen/` and business rules in `factorycare/prompts/Rules/`. If a requirement changes, update that document first, then the prompt and the code. Reported problems that do not need their own prompt are recorded in [12-issue-log.md](../../docs/12-issue-log.md) (Turkish).

## Prompt template
| Heading | Content |
|---|---|
| **Objective** | Goal in one sentence |
| **Read** | Context: the documents this task depends on |
| **Scope / Instructions** | What to build and which screens and collections it uses |
| **Authorization, rules and errors** | Access rules and failure behavior |
| **Tests and acceptance** | What must be tested and when the work is accepted |
| **Out of scope and report** | Deliberate exclusions and the expected report |
| **Acceptance criteria** | Numbered, verifiable items (`AC-x.y`) with their test |
| **Outputs** | Main files produced |

`Acceptance criteria` and `Outputs` were added after P13 to make the result traceable. They restate the original acceptance text and were not part of the prompts given to the assistant; the sections above them are the original prompts. In P14 the text given to the assistant is quoted under `Original prompt` and everything else was added later. P15 was rearranged into this template after use; its introduction states what was added. P16, P17 and P18 quote their prompts like P14.

The access, screen, rule and module documents were later moved from `docs/` to [`factorycare/prompts/`](../README.md). Only the file paths in the prompts were updated; the quoted prompt in P16 keeps the old names `05-ui-ux-guidelines.md` (now `Screen/Design.md`) and `07-navigation-and-screen-flow.md` (now `Screen/Navigation.md`).

## Shared rules
Rules that apply to every prompt are in `CLAUDE.md`: Flutter, Riverpod, GoRouter and Material 3; Turkish UI with English identifiers; feature-first folders; authorization in Firestore Rules; Authentication and Firestore only.

## Order and traceability
Paths are relative to `factorycare/`. Later prompts also changed shared files such as `router.dart` and `firestore.rules`; in the git history P01–P13 have one commit each, while the work from P14 on is grouped into fewer commits by topic.

| # | Prompt | Main code | Test files | Test IDs (`docs/09`) |
|---|---|---|---|---|
| P01 | [Project setup](01-project-setup.md) | `android/app/build.gradle.kts`, `android/app/src/main/AndroidManifest.xml`, `android/app/src/main/kotlin/com/enescatalbas/factorycare/MainActivity.kt`, `lib/main.dart` | — | — |
| P02 | [Firebase setup](02-firebase-setup.md) | `firestore.rules`, `firestore.indexes.json`, `firebase.json`, `lib/app/firebase_startup.dart`, `lib/shared/firebase/firestore_collections.dart` | `widget_test.dart`, `rules.test.mjs`, `index_coverage_test.dart` | TEST-SEC-01–04 |
| P03 | [Authentication](03-authentication.md) | `lib/app/app.dart`, `lib/app/router.dart`, `lib/features/auth/` | `widget_test.dart`, `session_test.dart`, `rules.test.mjs` | TEST-AUTH-01/02, TEST-SEC-01/02 |
| P04 | [Core architecture](04-core-architecture.md) | `lib/app/app_shell.dart`, `lib/app/app_theme.dart`, `lib/core/` | `shell_test.dart`, `core_test.dart` | TEST-UI-01 |
| P05 | [Dashboard](05-dashboard.md) | `lib/features/dashboard/` | `dashboard_test.dart`, `rules.test.mjs` | TEST-DASH-01 |
| P06 | [Machine management](06-machine-management.md) | `lib/features/machines/` | `machine_test.dart`, `rules.test.mjs` | TEST-MACHINE-01, TEST-DATA-01 |
| P07 | [Fault management](07-fault-management.md) | `lib/features/faults/` | `fault_test.dart`, `rules.test.mjs` | TEST-FAULT-01/02, TEST-SEC-04 |
| P08 | [Work orders](08-work-orders.md) | `lib/features/work_orders/` | `work_order_test.dart`, `rules.test.mjs` | TEST-WORK-01/02, TEST-SEC-03 |
| P09 | [Maintenance](09-maintenance.md) | `lib/features/maintenance/` | `maintenance_test.dart`, `rules.test.mjs` | TEST-MAINT-01 |
| P10 | [Inventory](10-inventory.md) | `lib/features/inventory/` | `inventory_test.dart`, `rules.test.mjs` | TEST-INV-01/02 |
| P11 | [User and role management](11-user-and-role-management.md) | `lib/features/users/` | `users_test.dart`, `rules.test.mjs` | TEST-ADMIN-01/02 |
| P12 | [Reporting](12-reporting.md) | `lib/features/reporting/` | `reporting_test.dart`, `rules.test.mjs` | TEST-REPORT-01 |
| P13 | [Testing and finalization](13-testing-and-finalization.md) | `integration_test/app_flow_test.dart`, `test_driver/integration_test.dart`, `lib/shared/firebase/app_transaction.dart` | `app_flow_test.dart`, `index_coverage_test.dart`, `rules.test.mjs` | TEST-UI-01, all of the above |
| P14 | [Turkish text support (corrective)](14-turkish-text-support.md) | `lib/core/text/turkish.dart`, `lib/app/app.dart`, `lib/app/firebase_startup.dart` | `turkish_test.dart`, `turkish_text_test.dart` | TEST-UI-01 |
| P15 | [Demo data seeding](15-demo-data-seeding.md) | `firestore-tests/demo-seed/` | `emulator-check.mjs`, `demo_data_test.dart` | TEST-DASH-01, TEST-INV-01, TEST-SEC-03/04 |
| P16 | [UI/UX redesign and new logo](16-ui-redesign.md) | `lib/app/app_theme.dart`, `lib/core/widgets/`, `lib/features/`, `assets/images/emblem.png` | `core_test.dart`, `shell_test.dart`, `dashboard_test.dart`, `fault_test.dart`, `machine_test.dart`, `work_order_test.dart` | TEST-UI-01, TEST-DASH-01 |
| P17 | [Performance analysis and faster page opening](17-performance-optimization.md) | `lib/core/data/local_copy.dart`, `lib/features/` (providers, repositories) | `local_copy_test.dart`, `performance_test.dart` | TEST-PERF-01 |
| P18 | [Fault photos without a paid Firebase plan](18-fault-photos.md) | `lib/features/faults/`, `lib/features/work_orders/`, `PhotoShrinker.kt`, `firestore.rules` | `fault_photo_test.dart` (widget and Android), `rules.test.mjs` | TEST-PHOTO-01 |
