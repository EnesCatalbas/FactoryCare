# Stok ve yedek parça modülü

## Amaç ve kapsam
Parça kataloğu, depo ve hareket defteriyle mevcut miktarı takip eder. Liste/detay, stok girişi, iş emrine bağlı tüketim, eşik görüntüsü ve transaction kapsamda. Satın alma/tedarikçi/ERP, barcode ve offline stok yoktur.

## Koleksiyonlar / ekranlar
`spare_parts`, `warehouses`, `stock_movements`, `work_orders`, `maintenance_records`; ekran 20 Spare Parts and Inventory, 21 Stock Movement, 19 Maintenance Record.

## Yetki / akış
Admin/Manager parça/depo tanımı ve giriş/adjustment yapar. Assigned Technician ilgili işte parça tüketir ve bağlı stock movement üretir; parça/depo bakiyesini doğrudan düzenleyemez. Hareketler Manager/Admin ve ilgili Technician’a gösterilir. Eşik altı gösterge yalnız uyarıdır, otomatik sipariş oluşturmaz.

## İş kuralları / doğrulama
Parça code benzersiz; quantity/reorderLevel ≥0; movement quantity >0. Çıkışta transaction bakiyeyi okur, yeterlilik kontrolü, balance decrement ve stock movement append tek atomik işlem. Hareket geçmişi değişmez; yanlış kayıt dengeleyici hareketle düzeltilir. Birim/depo/parça referansı doğrulanır.

## Hatalar
Stok yetersiz, concurrent transaction retry/abort, yanlış iş ataması, duplicate submit, Rules reddi veya bağlantı kaybı. Kullanıcıya güncel bakiye gösterilir; failed transaction success sayılmaz.

## Kabul ve test
FR-INV-001, eksi stok imkânsızlığı, audit history ve role limits. TEST-INV-01/02, TEST-SEC-03. Prompt P10.

## Bağımlılıklar
P08 iş emri ve P09 bakım; stok transaction/role Rules için P02/P04 altyapısı.

## P10 uygulama notları (uygulandı)
- Ekranlar: `/inventory` (liste, arama, eşik altı filtresi, depo yönetimi), `/inventory/new`, `/inventory/:id`, `/inventory/:id/edit`, `/inventory/movements` (değişmez defter, `partId`/`workOrderId` filtreleri), `/inventory/movements/new?partId=&workOrderId=&type=` (ekran 21). İş emri detayında "Kullanılan parçalar" kartı vardır.
- Bakiye yalnız hareketle değişir. İstemci tek transaction'da parçayı okur, `expectedBalance` ile bayat bakiyeyi yakalar, yetersiz stokta reddeder, hareketi ekler ve `quantityOnHand` + `lastMovementId` alanlarını günceller. Rules aynı işlemi `getAfter` ile doğrular: hareket yeni olmalı, parçaya ait olmalı, `balanceAfter` yeni bakiyeye eşit olmalı, `in/out/adjustment` aritmetiği tutmalı; hareket tek başına veya bakiye tek başına yazılamaz.
- Teknisyen yalnız kendisine atanmış, **başlamış (in_progress) veya tamamlanmış** iş emrinde `out` hareketi üretir; parça kataloğunu düzenleyemez. Admin/Manager giriş, çıkış ve (gerekçeli, ± yönlü) düzeltme yapar. Hareket güncellenmez/silinmez; hata, ters hareketle düzeltilir.
- Bakım bağlantısı: iş emrine bağlı hareket, o iş emrinin bakım kaydı (`wo_<id>`) varsa `maintenanceRecordId` ile işaretlenir; bakım kaydı oluşturulurken iş emrinde tüketilen parçalar `usedPartIds` olarak yazılır.
- Sınırlar: parça listesi ilk 200 kayıt (ad sırası) üzerinde istemci tarafında filtrelenir; parça kodu tekilliği sorguyla denetlenir (eşzamanlı iki oluşturma yarışı Rules ile engellenemez); pasif parçada yalnız düzeltme yapılabilir. Satın alma, tedarikçi, barkod ve offline defter yoktur.
