# Prompt 17 — Performance analysis and faster page opening

This prompt was used after P16 to improve the delivered application; it is not part of the P01–P13 build order. The section "Original prompt" is the text given to Claude Code. The other sections were added after implementation.

## Objective
Find why pages open slowly the first time and shorten the opening time without changing the design or the way the application works.

## Read
`CLAUDE.md`, `docs/03-technical-architecture.md`, `docs/06-authentication-authorization.md`, `docs/09-testing-strategy.md`, `docs/firebase-setup.md` (sections 3 and 5), and the providers, repositories and screens under `factorycare/lib/`.

## Original prompt
```text
Mobil uygulamamı performans açısından detaylı incele. Özellikle sayfaların ilk açılışında yaşanan yavaşlık ve uzun yükleme sürelerinin nedenlerini tespit et.

* Yavaşlığa neden olan kodları, API isteklerini, veritabanı sorgularını incele.
* Gereksiz işlemleri ve performans darboğazlarını belirle.
* Tespit ettiğin sorunlar için somut çözüm önerileri sun.
* Mevcut tasarımı ve uygulama işleyişini bozmadan performans iyileştirmeleri yap.

Önceliğin sayfaların ilk açılış süresini azaltmak ve uygulamayı daha hızlı, akıcı hale getirmek olsun. Önce sorunları analiz et, ardından iyileştirmeleri uygula.
```

## Finding
| Cause | Change |
|---|---|
| Most lists and detail pages waited for the server on every visit and showed an empty page meanwhile | The copy Firestore keeps on the device is shown at once; the server result always replaces it |
| Sections of a detail page started loading only after the main record had arrived | With a local copy they load at the same time |
| The query for machine or part names (up to 200 records) was repeated on page visits | Names, machine options and technicians are kept for 5 minutes and reloaded after a change on this device |
| The dashboard waited for the server profile at every app start | A user who is still signed in starts with the local profile, which the server profile then confirms or replaces |
| Debug builds compile code while running | Not solved: Windows Smart App Control blocks the release build on the development PC |

Paging and indexes were already correct. Edit forms, dashboard counts and reports do not use the local copy.

## Result
Average opening times in debug builds on the same Android emulator, with local demo data and 150 ms of added network delay (two runs before, one run after). The page rows leave out the machine list, which was already kept in memory.

| | Before | After |
|---|---|---|
| First visit of a page | 517–564 ms | 386 ms |
| Later visits | 426–428 ms | 196 ms |
| App opened again while signed in | 396–451 ms | 311 ms |

## Acceptance criteria (added after implementation)
Tests are in `local_copy_test.dart` unless another file is named.
- **AC-17.1** Lists and detail pages show the local copy first and then the server result. Test: "shows the local page while loading, then the server page", "detail shows the local record until the server answers", "server result and error win over the local copy"
- **AC-17.2** An empty local copy is never shown as an empty list. Test: "an empty local copy is not shown as an empty list"
- **AC-17.3** Records disappear when the server denies the read. Test: "a denied read removes the local records"
- **AC-17.4** The server profile decides: disabled accounts are blocked, a changed role is applied, and a new sign-in waits for the server. Test: "a disabled account is blocked by the server answer", "a changed role replaces the local one", "a new sign-in waits for the server"
- **AC-17.5** An open list reloads with the new scope when the role changes. Test: "a role change reloads the open list with the new scope"
- **AC-17.6** Machine names are downloaded once for several pages. Test: "machine names are downloaded once for several pages"
- **AC-17.7** Existing behavior is preserved. Test: full Flutter test suite; `app_flow_test.dart` and `demo_data_test.dart` on an Android emulator

## Known limits
Not measured on a physical phone or against the live project. A page never opened on the device has no local copy and still waits for the server. A disabled user can briefly see the interface with records already on the device until the server profile arrives; Firestore Rules still check every server read and write. A release build needs another computer or a build service.

## Outputs
`factorycare/lib/core/data/local_copy.dart`; providers and repositories under `factorycare/lib/features/`; `factorycare/test/core/local_copy_test.dart`, `factorycare/integration_test/performance_test.dart`; `docs/03-technical-architecture.md`, `docs/06-authentication-authorization.md`, `docs/09-testing-strategy.md`, `docs/demo-data.md`. Commit `3867d9c`.
