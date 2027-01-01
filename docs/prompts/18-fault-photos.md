# Prompt 18 — Fault photos without a paid Firebase plan

This prompt was used after P17 to extend the delivered application; it is not part of the P01–P13 build order. The section "Original prompt" is the text given to Claude Code. The other sections were added after implementation.

## Objective
Let users add photos to the application without the paid Firebase plan and without slowing the application down.

## Read
`CLAUDE.md`, `docs/03-technical-architecture.md`, `docs/04-database-design.md`, `docs/06-authentication-authorization.md`, `docs/modules/fault-management.md`, `factorycare/firestore.rules`, and the fault and work order features under `factorycare/lib/features/`.

## Original prompt
```text
Fotoğraf yükleme özelliğini firebase ücretli sürümünü kullanmadan uygulamaya nasıl ekleyebiliriz? Çözüm öner, onayımdan sonra kod yaz. Önereceğin çözüm uygulama hızını olumsuz etkilemesin.
```

Claude Code proposed the solution below first. The code was written after the reply "Evet, uygula".

## Approved solution
| Topic | Decision |
|---|---|
| Storage | Cloud Storage needs the paid Blaze plan, so each photo is its own small document in `fault_reports/{id}/photos/{1-3}` |
| Scope | Fault photos only, at most 3 per fault; this is a documented exception to the earlier "no uploads" rule |
| Size | The phone shrinks each photo to at most 1280 px and 200 KB and removes its location data; Rules reject more than 300 KB |
| Sending | The fault is saved first and the photos follow; a failed photo can be sent again |
| Speed | Lists, dashboard and reports never download photos; the detail page opens first and its photos load afterwards |

## Authorization, rules and errors
- Only the reporter adds photos, and only while the fault is `open`. Photos cannot be changed, deleted or listed.
- The reporter, Admin, Maintenance Manager and the technician assigned to the linked work order can open them. All of this is enforced in Firestore Rules.
- A photo that is being sent, failed, cannot be opened or has not arrived is explained in its own tile; the fault itself is not affected.

## Result
Average opening times of the pages in debug builds on the same Android emulator, with local demo data and added network delay (two runs each, in alternating order). The PC was short of memory, so the times are higher than in P17 and only the two columns can be compared.

| | Before | After |
|---|---|---|
| First visit of a page | 1155 ms | 1146 ms |
| Later visits | 512 ms | 507 ms |

## Acceptance criteria (added after implementation)
Tests are in `test/features/faults/fault_photo_test.dart` unless another file is named.
- **AC-18.1** The fault is saved before its photos, and a slow or failed photo never blocks or loses it. Test: "photos are sent after the fault and shown on its page", "a slow or failed photo never blocks or loses the fault"
- **AC-18.2** Photos are optional, and a camera or gallery failure is explained. Test: "a failed picker is explained; photos stay optional"
- **AC-18.3** A photo taken before Android closed the app is recovered. Test: "a photo taken before Android closed the app comes back"
- **AC-18.4** Lists show the number of photos without reading them. Test: "lists show the count without reading photos"
- **AC-18.5** Rules limit who adds photos, when, how many and how large. Test: `rules.test.mjs` — "fault photos: the reporter adds up to photoCount small photos while the fault is open"; "only the reporter may resend, and only while it is open"
- **AC-18.6** Of the technicians, only the one assigned to the linked work order can open the photos. Test: `rules.test.mjs` — "fault photos: read by the reporter, staff and the technician of the linked order only", "fault photo fields: count is fixed at creation, the order link is staff-only and must match"; "the assigned technician sees the fault photos on the order"; `integration_test/fault_photo_test.dart` — "3. only the assigned technician gains access"
- **AC-18.7** A photo becomes a small upright JPEG on Android. Test: `integration_test/fault_photo_test.dart` — "1. any photo becomes a small upright JPEG"
- **AC-18.8** A photo opens large, and the form and detail fit a small phone. Test: "detail opens a photo large and retries a failed one", "form and detail fit a small phone with large text"
- **AC-18.9** Pages do not open more slowly. Checked with `performance_test.dart`; it prints times and has no pass limit.
- **AC-18.10** Existing behavior is preserved. Test: full Flutter test suite; `app_flow_test.dart` on an Android emulator

## Known limits
The real camera and gallery screens, a physical phone and an upload to the live project were not tested during implementation. The free 1 GiB holds about 5,000 photos and is shared with all other records. If a second work order is opened for the same fault, only the technician of the latest one sees the photos.

## Outputs
`fault_photo_picker.dart`, `fault_photo_repository.dart`, `fault_photo_providers.dart` and `fault_photos.dart` in `factorycare/lib/features/faults/`; `PhotoShrinker.kt`; `image_picker` package; `factorycare/firestore.rules`; fault and work order models, repositories and screens; `fault_photo_test.dart` in `factorycare/test/features/faults/` and `factorycare/integration_test/`; `CLAUDE.md` and the related files in `docs/`. Commit `be60a1e`; the Rules were deployed to the live project after approval.
