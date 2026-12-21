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
