# 9 – Bakım yönetimi modülü: yetkiler

Erişimin tek kaynağı Authorization.md dosyasıdır; burada modüle özgü kısım yer alır. Modül tanımı: base.md.

**Amaç:** Planlamayı Admin/Manager'a, bakım kaydını yalnız işi yapan teknisyene veya yönetime açmak; geçmişi korumak.

**Bağlam:** P-2.2 yardımcıları (assignedToMe, workOrderOf), P-8.4 iş emri kuralları.

## Promptlar

### P-9.4 – Bakım Rules
```text
firestore.rules:
- maintenance_plans: read Admin/Manager/Technician; create/update Admin/Manager. Zorunlu name, machineId, intervalDays (int > 0),
  nextDueAt, status, createdById, damgalar; isteğe bağlı taskChecklist (liste), lastCompletedAt, description. createdById
  kendisi ve değişmez, machineId değişmez; aynı durum, active→paused|retired, paused→active|retired; delete yok.
- maintenance_records: read Admin/Manager; Technician kendi kaydı veya kendisine atanmış işin kaydı; Technician atanmış işinin
  henüz olmayan "wo_<id>" belgesini de get edebilir (kaydın olmadığını öğrenmek için).
  create: performedById kendisi, dolu özet, performedAt en çok 5 dakika ileri, makine var; workOrderId varsa belge kimliği
  "wo_"+workOrderId, iş completed ve makinesi aynı; planId varsa plan active; süre int >= 0; usedPartIds liste. Technician'da
  planId olamaz ve iş kendisine atanmış olmalı.
  update: yalnız Admin/Manager ve yalnız summary, updatedAt. delete yok.
```

## Kabul Kriterleri
- **AC-9.4** Atanmamış teknisyen reddedilir. Test: maintenance_test.dart

## Kapsam Dışı
Plan kaydı için tekillik (Rules sorgu yapamaz; form meşgulken kilitlenir).

## Çıktılar
firestore.rules, firestore-tests/rules.test.mjs
