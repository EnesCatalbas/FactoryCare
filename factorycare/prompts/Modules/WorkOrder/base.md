# 8 – İş emri yönetimi modülü

Yetkiler: authz.md. Ekranlar: WorkOrderScreen.md.

**Amaç:** Arıza veya planlı ihtiyaç için iş emri açmak, teknisyene atamak, durumunu ve tamamlama özetini izlemek.

**Bağlam:** P-7 arıza modeli (FaultPriority, photoCountOf), P-6 makineler, P-1.2 runAppTransaction.

## Promptlar

### P-8.1 – İş emri modeli ve doğrulama
```text
lib/features/work_orders/models/work_order.dart: WorkOrderStatus (open Açık, assigned Atandı, in_progress Devam ediyor,
completed Tamamlandı, cancelled İptal edildi; canCancel ve canReassign yalnız open/assigned; lifecycle), WorkOrder
(tryParse, isOverdue), WorkOrderInput, WorkOrderPlanChange (clearDueAt), TechnicianOption, WorkOrderFilters
(status=active → activeOnly).
lib/features/work_orders/data/work_order_validation.dart: başlık 3–120; makine zorunlu; açıklama ≤2000; termin bugünden
önce olamaz; tamamlama özeti 1–2000.
```

### P-8.2 – İş emri repository
```text
lib/features/work_orders/data/work_order_repository.dart: WorkOrderScope, WorkOrderPage, WorkOrderRepository ve Firestore
uygulaması.
- list: Technician'da assignedTechnicianId == uid; machineId, status/activeValues, priority; createdAt azalan; 20.
- forFault(faultId): en çok 10, yeniden eskiye. activeTechnicians: rol technician, status active, ada göre, en çok 100.
- create: makine var ve aktif, kaynak arıza var, teknisyen aktif Technician olmalı. Tek batch: iş emri (teknisyen
  varsa assigned, yoksa open; makine kodu kopyası; arızada fotoğraf varsa faultPhotoCount) ve fotoğraflı, kapanmamış
  arızada photoWorkOrderId. Arıza durumu değişmez.
- updatePlan (öncelik, teknisyen, termin), cancel, start, complete: ortak _guarded transaction'ı güncel durumu okur;
  beklenen durum veya atanan teknisyen değişmişse "İş emri siz işlem yaparken güncellendi (şimdiki durum: …)" ile
  başlayan hatayla durur, üzerine yazmaz. Teknisyen atamak durumu
  assigned yapar. start startedAt, complete completedAt (sunucu zamanı) ve kırpılmış özeti yazar.
```

### P-8.3 – Sağlayıcılar
```text
lib/features/work_orders/providers/work_order_providers.dart: repository (sunucu/yerel), workOrderScope,
workOrderDetail/localWorkOrder(id), faultWorkOrders(faultId), activeTechnicians (5 dakika bellekte), WorkOrderListState ve
WorkOrderListController (P-7.3 ile aynı kalıp; Operator'de sorgu çalıştırmaz).
```

## Kabul Kriterleri
- **AC-8.5** İptal kaydı silmez. Test: work_order_test.dart

## Kapsam Dışı
SLA, onay zinciri, otomatik atama, birden çok teknisyen, başlamış işin yeniden atanması.

## Çıktılar
lib/features/work_orders/{models,data,providers}/
