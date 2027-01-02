# 12 – Raporlama modülü

Yetkiler: authz.md. Ekranlar: ReportScreen.md.

**Amaç:** Operasyon kayıtlarını dönem ve duruma göre saymak ve listelemek.

**Bağlam:** P-5.1 QueryFilter, P-5.2 applyFilters, P-9.3 PagedController, P-6–P-9 modelleri.

## Promptlar

### P-12.1 – Rapor modeli ve sorgu
```text
lib/features/reporting/models/report.dart: ReportSection (faults, work-orders, maintenance, plans, machines; etiket,
tür, koleksiyon,
tarih alanı, durumlar), ReportPeriod (7/30/90 gün veya aralık; varsayılan 30), ReportFilters (fromQuery: section, status, days,
from, to; metric=completed-maintenance → maintenance; role kapalı bölüm ilk izinli bölüme döner), ReportSummary.
Roller: Admin/Manager bütün bölümler; Technician work-orders ve maintenance; Operator faults.
lib/features/reporting/data/report_queries.dart: reportQueryFor(filters, uid, roleId, now): kapsam alanı (Operator reporterId;
Technician assignedTechnicianId veya performedById), durum, tarih. Aralık bitiş günü dahil; planlarda nextDueAt <= şimdi + gün
(gecikenler dahil, artan); diğerlerinde tarih azalan; makinelerde tarih yok, ada göre. İzin yoksa null.
```

### P-12.2 – Rapor repository ve sağlayıcılar
```text
lib/features/reporting/data/report_repository.dart: count (count() sorgusu) ve list (20'lik sayfa, koleksiyona göre modelin
tryParse'ı). mapReportError: failed-precondition için "Bu rapor filtresi için gerekli veritabanı dizini henüz hazır
değil. Başka bir filtre deneyin veya yöneticinize bildirin.", kalanı mapFirestoreError.
lib/features/reporting/providers/report_providers.dart: reportSummary(filters): her durum için paralel count, toplam bunların
toplamı; durumu olmayan bölümde tek count. ReportListController (PagedController).
```

## Kabul Kriterleri
- **AC-12.3** Başarısız sorgu hata gösterir, sıfır göstermez. Test: reporting_test.dart

## Kapsam Dışı
Grafik, dışa aktarma (PDF/Excel), zamanlanmış rapor, maliyet raporu.

## Çıktılar
lib/features/reporting/{models,data,providers}/
