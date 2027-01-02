# 8 – İş emri yönetimi modülü: yetkiler

Erişimin tek kaynağı Authorization.md dosyasıdır; burada modüle özgü kısım yer alır. Modül tanımı: base.md.

**Amaç:** Planlamayı Admin/Manager'a, yürütmeyi yalnız atanan teknisyene vermek.

**Bağlam:** P-2.2 yardımcıları, P-7.4 arıza kuralları.

## Promptlar

### P-8.4 – work_orders Rules
```text
firestore.rules /work_orders/{id}:
- Zorunlu: title, machineId, createdById, priority, status, damgalar. İsteğe bağlı: sourceFaultReportId,
  assignedTechnicianId, dueAt, machineCodeSnapshot, description, startedAt, completedAt, completionSummary, faultPhotoCount.
- assigned/in_progress/completed teknisyen ister; open'da teknisyen olamaz; teknisyenin rolü technician; completed için
  completedAt ve dolu completionSummary.
- read: Admin/Manager; atanan kişi; kaynak arızanın bildireni.
- create: Admin/Manager, createdById kendisi, status open veya assigned, teknisyen aktif, yürütme alanları yok.
- update (Admin/Manager): yalnız title, priority, status, assignedTechnicianId, dueAt, description, updatedAt;
  open→assigned|cancelled, assigned→cancelled veya aynı durum (terminal hariç); teknisyen yalnız open/assigned'da ve
  yalnız aktif teknisyene değişir; atanan sonradan pasifse iptal yine çalışır.
- update (atanan Technician): yalnız status, startedAt, completedAt, completionSummary, updatedAt; assigned→in_progress,
  in_progress→in_progress|completed; startedAt zaman damgası zorunlu; completedAt == request.time. delete yok.
```

## Kabul Kriterleri
- **AC-8.3** Diğer teknisyenlerin erişimi yoktur. Test: work_order_test.dart, rules.test.mjs

## Kapsam Dışı
Alan bazında okuma kısıtı; arıza sahibi belgeyi okuyabilir, arayüz yalnız özeti gösterir.

## Çıktılar
firestore.rules (work_orders), firestore-tests/rules.test.mjs
