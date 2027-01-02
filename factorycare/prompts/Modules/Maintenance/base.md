# 9 – Bakım yönetimi modülü

Yetkiler: authz.md. Ekranlar: MaintenanceScreen.md.

**Amaç:** Periyodik bakım planlarını izlemek ve yapılan bakımı kalıcı geçmişe yazmak.

**Bağlam:** P-6 makineler, P-8 iş emirleri, P-1.2 runAppTransaction, P-17.1 kopya kalıbı. Parça bağlantısı P-10'da
tamamlanır.

## Promptlar

### P-9.1 – Bakım modelleri ve doğrulama
```text
lib/features/maintenance/models/maintenance.dart: PlanStatus (active Aktif, paused Duraklatıldı, retired Emekli; next,
isTerminal), nextDueAfter(tarih, gün), MaintenancePlan (tryParse, isDue: aktif ve nextDueAt geçmiş), PlanInput,
PlanFilters (fromQuery: status, due=true, machineId), MaintenanceRecord (tryParse; idForWorkOrder → "wo_<işEmriId>"),
RecordInput, RecordFilters(machineId, planId).
lib/features/maintenance/data/maintenance_validation.dart: plan adı 3–120; makine zorunlu; aralık 1–3650 tam sayı;
sonraki tarih bugünden önce olamaz; açıklama ≤1000; en çok 30 görev, her biri ≤200; özet 3–2000; süre boş veya 0–10000.
```

### P-9.2 – Bakım repository
```text
lib/features/maintenance/data/maintenance_repository.dart: MaintenanceScope(uid, roleId; isStaff, isTechnician, canRead),
Paged<T>, MaintenanceRepository ve Firestore uygulaması. Sayfa boyu 20.
- listPlans: makine; dueOnly → status active ve nextDueAt <= şimdi; yoksa durum filtresi; nextDueAt artan.
- createPlan: makine var ve aktif; status active. updatePlan: emekli plan reddedilir, makine değişmez, tarih yalnız
  değiştiyse denetlenir, boş açıklama silinir. setPlanStatus: transaction'da beklenen durumu karşılaştırır.
- listRecords: Technician'da performedById == uid; makine/plan filtresi; performedAt azalan.
- createRecord, tek transaction: önce bütün okumalar. Makine var; iş emri varsa completed, aynı makine, Technician ise
  kendisine atanmış, "wo_<id>" kaydı yok; plan varsa active ve aynı makine. Sonra kayıt (performedAt = şimdi, makine kodu
  kopyası, varsa süre ve usedPartIds) ve planda lastCompletedAt ile nextDueAt = şimdi + aralık yazılır. Technician plana
  kayıt ekleyemez, iş emrisiz kayıt açamaz.
```

### P-9.3 – Sağlayıcılar ve sayfalı liste kalıbı
```text
lib/features/maintenance/providers/maintenance_providers.dart: repository (sunucu/yerel), maintenanceScope (hazır oturumdan),
planDetail/localPlan(id), workOrderRecord(iş emri), planRecords(plan, 5 kayıt).
PagedState<T,F> ve soyut PagedController<T,F> (initialFilters, allowed, fetch, fetchLocal; start, setFilters, refresh,
loadMore): P-17.1 kalıbı; kapsam değişince aynı filtreyle yeniden yükler; allowed false ise sorgu çalışmaz. Stok, kullanıcı ve
rapor listeleri bu sınıfı kullanacak. PlanListController, RecordListController.
```

## Kabul Kriterleri
- **AC-9.2** Planlı bakım tamamlanınca sonraki tarih ileri alınır. Test: maintenance_test.dart
- **AC-9.3** Bir iş emrinin en çok bir bakım kaydı olur. Test: maintenance_test.dart, rules.test.mjs

## Kapsam Dışı
Zamanlayıcı, otomatik iş emri, bildirim, kayıt silme, belge eki.

## Çıktılar
lib/features/maintenance/{models,data,providers}/
