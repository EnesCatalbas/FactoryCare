# 5 – Dashboard modülü

Yetkiler: authz.md. Ekranlar: DashboardScreen.md.

**Amaç:** Kullanıcının rolüne uygun operasyon sayılarını gerçek kayıtlardan hesaplamak.

**Bağlam:** P-3.3 oturum, P-4 rotalar, P-16.2 RecordType. Kartların açtığı listeler P-6–P-12'de eklenir.

## Promptlar

### P-5.1 – Göstergeler ve sorgular
```text
lib/features/dashboard/models/dashboard_metric.dart: DashboardCount(count, fetchedAt) ve DashboardMetric(etiket, tür, rota):
- machines "Toplam makine" → /machines; activeFaults "Açık arıza" → /faults?status=active
- openWorkOrders "Açık iş emri" → /work-orders?status=active
- pendingPlans "Bekleyen bakım" → /maintenance-plans?due=true
- completedMaintenance "Tamamlanan bakım (30 gün)" → /reports?metric=completed-maintenance&days=30
- criticalFaults "Kritik arıza" → /faults?priority=critical&status=active
lib/features/dashboard/data/dashboard_queries.dart: FilterOp, QueryFilter, MetricQuery, metricQueryFor(metric, user, now).
- machines: bütün roller, filtresiz.
- activeFaults: status in [open, triaged, in_progress]; criticalFaults ayrıca priority == critical. Admin/Manager
  tümü; Operator reporterId == uid; Technician null.
- openWorkOrders: Admin/Manager status in [open, assigned, in_progress]; Technician assignedTechnicianId == uid ve
  status in [assigned, in_progress]; Operator null.
- pendingPlans: status == active ve nextDueAt <= şimdi; Operator null.
- completedMaintenance: performedAt >= şimdi − 30 gün; Technician performedById == uid; Operator null.
metricsFor sorgusu olan göstergeleri verir. urgentMetricsFor: teknisyende açık iş emri ve bekleyen bakım,
diğerlerinde kritik ve açık arıza. scopeDescription: yönetimde "Kapsam: tüm operasyon kayıtları", teknisyende "Kapsam:
size atanan işler ve kendi bakım kayıtlarınız", operatörde "Kapsam: kendi arıza bildirimleriniz ve makineler".
```

### P-5.2 – Sayım ve sağlayıcı
```text
lib/features/dashboard/data/dashboard_repository.dart: DashboardRepository.count(query), Firestore count() sorgusu;
applyFilters(query, filters) DateTime'ı Timestamp'e çevirir ve raporda da kullanılır.
lib/features/dashboard/providers/dashboard_providers.dart: dashboardMetricProvider (family, yeniden denemesiz)
sessionScopeProvider'ı izler, her gösterge bağımsız yüklenir, bellekte kalır. Sorgu null ise yetki hatası.
Hata asla sıfır olarak döndürülmez.
```

## Kabul Kriterleri
- **AC-5.3** Başarısız sayım hata olarak görünür, sıfır olarak değil. Test: dashboard_test.dart

## Kapsam Dışı
Grafik, gerçek zamanlı sayaç, push bildirimi, özel analitik.

## Çıktılar
lib/features/dashboard/{models,data,providers}/
