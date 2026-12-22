# Bakım yönetimi modülü

## Amaç ve kapsam
Periyodik bakım planını izlemek ve atanmış işi tamamlayan kullanıcının kalıcı bakım geçmişi oluşturmasını sağlar. Karmaşık planlayıcı/cron yoktur; due date uygulama sorgusunda hesaplanır, otomatik work order üretimi yoktur.

## Koleksiyonlar / ekranlar
`maintenance_plans`, `maintenance_records`, `machines`, `work_orders`, `users`; ekran 18 Maintenance Plan, 19 Maintenance Record, makine ve iş detayları 11/17.

## Yetki / akış
Manager/Admin plan oluşturur, düzenler, duraklatır veya emekliye ayırır. Manager ya da assigned Technician tamamlanmış işi bakım kaydına dönüştürür; record’a makine, yapan, tarih, özet, opsiyonel plan/iş ve kullanılan parçalar bağlanır. Technician geçmişi değiştiremez/silemez.

## Kurallar / doğrulama
Plan aralığı pozitif, makine mevcut, nextDueAt geçerli. Tamamlanan bakım yeni record’dur; geçmiş kayıt üzerinden plan son tamamlanma tarihi/due date güncellenir. Aynı bakım için yinelenen submit önlenir. Kullanılan parçalarla stock movement tutarlı olmalı.

## Hatalar
İş ataması değişmiş, plan pasif, yetersiz stok veya transaction başarısız olabilir. Birleştirilmiş bakım/stok işlemi atomik yapılır; kayıtlardan biri başarısızsa başarı gösterilmez.

## Kabul ve test
FR-MAINT-001: plan CRUD/deactivate, record create, immutable operational history ve doğru makine/iş bağı. TEST-MAINT-01, TEST-INV-01. Prompt P09.

## Bağımlılıklar
P06 machine ve P08 work order; parça seçimi/tüketim P10 ile koordine edilir.

## P09 uygulama notları (uygulandı)
- Ekranlar: `/maintenance-plans` (liste, `status`/`due`/`machineId` filtreleri), `/new`, `/:id`, `/:id/edit`, `/records` (geçmiş), `/record/new?workOrderId=|planId=`.
- Plan durumu: active → paused/retired, paused → active/retired; retired son durumdur. Plan silinmez; makine sonradan değişmez. Yazma yalnız Admin/Manager (Rules).
- Kayıt: Admin/Manager veya atanmış Teknisyen, **tamamlanmış** iş emrinden. Kayıt kimliği `wo_<workOrderId>` olduğundan iş emri başına tek kayıt Rules ile garanti edilir. Teknisyen plana bağlı kayıt oluşturamaz. Kayıtlar eklemeli tutulur: yalnız personel `summary` düzenleyebilir, silme yok.
- Plana kayıt tek transaction'da yazılır: kayıt + planın `lastCompletedAt` ve `nextDueAt = performedAt + intervalDays`. Biri başarısız olursa hiçbiri yazılmaz. Yalnız aktif plana kayıt eklenebilir.
- Bilinen sınır: iş emrine bağlı olmayan (yalnız plan/makine) kayıtlarda çift gönderim koruması arayüzdeki meşgul-kilididir; Rules tekilliği sorgulayamaz.
- Parça tüketimi P10 kapsamındadır; P09'da `usedPartIds` yazılmaz. Zamanlayıcı, otomatik iş emri ve Storage yoktur.
