# 10 – Stok ve yedek parça modülü

Yetkiler: authz.md. Ekranlar: InventoryScreen.md.

**Amaç:** Parça kataloğunu ve depoları tutmak; stok bakiyesini yalnız değişmez hareket kayıtlarıyla değiştirmek.

**Bağlam:** P-9.2 MaintenanceScope/Paged, P-9.3 PagedController, P-8 iş emirleri, P-1.2 runAppTransaction.

## Promptlar

### P-10.1 – Stok modelleri ve doğrulama
```text
lib/features/inventory/models/inventory.dart: MovementType (in Stok girişi, out Stok çıkışı / kullanım, adjustment Düzeltme),
formatQty (tam sayıda ondalık yok), SparePart (tryParse; isLow: miktar <= eşik), PartInput, Warehouse, StockMovement (tryParse),
MovementInput (increase yalnız düzeltmede, expectedBalance), MovementResult, MovementFilters(partId, workOrderId).
lib/features/inventory/data/inventory_validation.dart: ad 2–120, kod ≤40, birim ≤20, eşik >= 0, açıklama ≤500, depo adı ≤80, depo
kodu ≤20, miktar 0'dan büyük ve ≤1.000.000, not ≤300; düzeltmede gerekçe zorunlu. Virgül ondalık ayırıcı kabul edilir.
Parça ve depo kodu yalnız kırpılır; makine kodunun aksine büyütülmez ve karakter kısıtı yoktur.
```

### P-10.2 – Stok repository
```text
lib/features/inventory/data/inventory_repository.dart: InventoryRepository ve Firestore uygulaması.
- listParts ada göre 200; listWarehouses 100. createPart: kod tekil, depo var, quantityOnHand 0. updatePart miktara dokunmaz.
  createWarehouse kod tekil; setWarehouseActive. Kod tekilliği büyük/küçük harfe duyarlıdır: "abc-1" ile "ABC-1" iki ayrı
  koddur.
- listMovements: Technician'da performedById == uid; parça ve iş emri filtreleri; occurredAt azalan; 20.
- recordMovement, tek transaction: parçayı, depoyu ve varsa iş emri ile bakım kaydını okur. expectedBalance güncel bakiyeden
  farklıysa durur ve güncel bakiyeyi yazar; pasif parçada yalnız düzeltme; sonuç eksi olamaz; iptal edilmiş iş emrine
  kayıt yok. Technician yalnız out,
  kendisine atanmış ve in_progress/completed işte. Sonra hareketi (balanceAfter, varsa workOrderId ve maintenanceRecordId,
  sunucu zamanı) ekler ve parçada quantityOnHand, lastMovementId, updatedAt yazar.
```

### P-10.3 – Sağlayıcılar
```text
lib/features/inventory/providers/inventory_providers.dart: repository (sunucu/yerel), parts/localParts (boş kopya null),
partDetail/localPart(id), warehouses, partMovements (5), workOrderMovements (50), partLabels ("Ad (KOD)", 5 dakika bellekte),
MovementListController (PagedController).
```

## Kabul Kriterleri
- **AC-10.1** Giriş ve çıkış bakiyeyi defter kaydıyla birlikte değiştirir. Test: inventory_test.dart, rules.test.mjs
- **AC-10.2** Stok eksiye düşmez. Test: inventory_test.dart
- **AC-10.3** Eskimiş bakiye işlemi durdurur; bakiye ve defter tutarlı kalır. Test: inventory_test.dart

## Kapsam Dışı
Satın alma, tedarikçi, barkod, depo başına bakiye, çevrimdışı defter.

## Çıktılar
lib/features/inventory/{models,data,providers}/
