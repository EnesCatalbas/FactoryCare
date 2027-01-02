# 6 – Makine yönetimi modülü: yetkiler

Erişimin tek kaynağı Authorization.md dosyasıdır; burada modüle özgü kısım yer alır. Modül tanımı: base.md.

**Amaç:** Makine ve tanım kayıtlarını bütün aktif kullanıcılara okutmak, yalnız Admin/Manager'a yazdırmak.

**Bağlam:** P-2.2 yardımcıları (keysAre, defRef, definitionDeleteOk).

## Promptlar

### P-6.5 – Makine ve tanım Rules
```text
firestore.rules:
- factories (isteğe bağlı address, timezone), departments (factoryId, description), production_lines (factoryId
  zorunlu; departmentId, description), machine_categories (description): read aktif kullanıcı; create/update
  Admin/Manager; name ve code dolu, isActive bool, yalnız bilinen alanlar, zaman damgaları doğru.
- warehouses (factoryId, location): aynı kurallar, read yalnız Admin/Manager/Technician.
- machines: zorunlu name, code, productionLineId, categoryId, status; isteğe bağlı manufacturer, model,
  serialNumber, commissionedAt (timestamp), notes; status dört değerden biri; read aktif kullanıcı; create/update
  Admin/Manager; delete yok.
- Yeni seçilen hat, kategori, fabrika, bölüm ve depo isActive == true olmalı; kayıttaki eski seçim korunabilir.
- Tanım silme: yalnız Admin ve yalnız isActive == false.
rules.test.mjs: her maddeye izin ve ret testi; rol ve tür başına.
```

## Kabul Kriterleri
- **AC-6.3** Makineyi yalnız Admin ve Manager yazar. Test: machine_test.dart, rules.test.mjs
- **AC-6.7** Tanımı yalnız Admin ve yalnız devre dışıyken siler; devre dışı tanım yeni kayda bağlanamaz. Test:
  rules.test.mjs

## Kapsam Dışı
Kod tekilliğinin Rules ile zorlanması (Rules sorgu yapamaz; repository denetler).

## Çıktılar
firestore.rules, firestore-tests/rules.test.mjs
