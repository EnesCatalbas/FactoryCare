# 10 – Stok ve yedek parça modülü: yetkiler

Erişimin tek kaynağı Authorization.md dosyasıdır; burada modüle özgü kısım yer alır. Modül tanımı: base.md.

**Amaç:** Bakiyeyi yalnız aynı işlemde yazılan, değişmez bir hareketle değiştirilebilir kılmak.

**Bağlam:** P-2.2 yardımcıları, P-8.4 iş emri kuralları. warehouses kuralları P-6.5'tedir.

## Promptlar

### P-10.4 – Stok Rules
```text
firestore.rules:
- spare_parts: read Admin/Manager/Technician; create Admin/Manager, quantityOnHand 0 ve lastMovementId yok. Zorunlu name, code,
  unit, quantityOnHand >= 0, reorderLevel >= 0, isActive, damgalar; isteğe bağlı description, warehouseId, lastMovementId.
  update Admin/Manager: miktar ve lastMovementId değişmez ya da stockChangeOk; Technician: yalnız quantityOnHand, lastMovementId,
  updatedAt, miktar azalır, hareket türü out ve stockChangeOk. delete yok.
- stockChangeOk: lastMovementId önceden yok, aynı işlemde oluşur (existsAfter/getAfter); parçası, yapan kişisi ve balanceAfter
  uyar; yeni miktar in'de eski+miktar, out'ta eski−miktar, adjustment'ta eski±miktar.
- stock_movements: read Admin/Manager, Technician yalnız kendi hareketi; create: performedById kendisi, quantity > 0,
  depo geçerli ve
  aktif, balanceAfter >= 0 ve işlem sonrası parçanın miktarına eşit, parçanın lastMovementId'si bu belge, adjustment'ta dolu note;
  Technician yalnız out ve kendisine atanmış in_progress/completed işte. update ve delete yok.
```

## Kabul Kriterleri
- **AC-10.4** Hareket değiştirilemez, silinemez. Test: rules.test.mjs
- **AC-10.5** Teknisyen yalnız atanmış ve başlamış işte parça kullanır. Test: inventory_test.dart, rules.test.mjs

## Kapsam Dışı
Parça kodu tekilliğinin Rules ile zorlanması.

## Çıktılar
firestore.rules, firestore-tests/rules.test.mjs
