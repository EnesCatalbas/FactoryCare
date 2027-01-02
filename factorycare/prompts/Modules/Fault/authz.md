# 7, 18 – Arıza yönetimi modülü: yetkiler

Erişimin tek kaynağı Authorization.md dosyasıdır; burada modüle özgü kısım yer alır. Modül tanımı: base.md.

**Amaç:** Operator'ü kendi bildirimleriyle sınırlamak, durum akışını Admin/Manager'a bırakmak, fotoğrafları yalnız ilgili
kişilere açmak.

**Bağlam:** P-2.2 yardımcıları; P-18.4 için P-8.4 iş emri kuralları.

## Promptlar

### P-7.4 – fault_reports Rules
```text
firestore.rules /fault_reports/{id}:
- read: bildiren veya Admin/Manager. create: Operator veya Admin/Manager; reporterId kendi UID'si; status open; makine
  var ve inactive değil; reportedAt ve damgalar request.time; closedAt, resolutionSummary, photoWorkOrderId yok.
- Zorunlu: machineId, reporterId, title, description, priority, status, reportedAt, damgalar. İsteğe bağlı:
  machineCodeSnapshot, machineNameSnapshot, closedAt, resolutionSummary, photoCount, photoWorkOrderId.
- update (Admin/Manager): reporterId, machineId, reportedAt, photoCount değişmez; open→triaged|cancelled,
  triaged→in_progress|cancelled, in_progress→resolved, resolved→closed veya aynı durum (closed/cancelled hariç);
  resolved/closed'da dolu resolutionSummary, closed'da closedAt timestamp.
- update (Operator): kendi open kaydında yalnız description ve updatedAt. delete yok.
```

### P-18.4 – Fotoğraf Rules
```text
fault_reports.photoCount ve work_orders.faultPhotoCount: yoksa kabul, varsa 1–3 tam sayı. photoWorkOrderId'yi yalnız
Admin/Manager değiştirir; getAfter ile o iş emrinin sourceFaultReportId'si bu arıza olmalıdır.
/fault_reports/{id}/photos/{slot}:
- get: Admin/Manager; bildiren Operator; photoWorkOrderId işi kendisine atanmış Technician.
- create: bildiren (Operator veya Admin/Manager), arıza open; slot '1'–'3' ve photoCount'u aşmaz; yalnız data (bytes,
  1 bayt–300 KB) ve createdAt == request.time. list, update, delete yok.
```

## Kabul Kriterleri
- **AC-7.2** Operator başkasının bildirimini okuyamaz. Test: fault_test.dart, rules.test.mjs
- **AC-18.5** Fotoğrafı kimin, ne zaman, kaç tane ve hangi boyutta ekleyeceğini Rules sınırlar. Test: rules.test.mjs,
  fault_photo_test.dart
- **AC-18.6** Teknisyenlerden yalnız bağlı işe atanan fotoğrafları açar. Test: rules.test.mjs, fault_photo_test.dart,
  integration_test/fault_photo_test.dart

## Kapsam Dışı
Teknisyenin arıza belgesini okuması (Rules ters arama yapamaz); aynı arızadan açılan iki iş emrinde fotoğrafı iki
teknisyene birden açmak (yalnız son iş emrinin teknisyeni görür).

## Çıktılar
firestore.rules (fault_reports, photos), firestore-tests/rules.test.mjs
