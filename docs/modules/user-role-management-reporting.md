# Kullanıcı, rol ve raporlama modülü

## Amaç ve kapsam
Admin’in kullanıcı profillerini, sabit dört rol/izin tanımlarını yönetmesi ve Admin/Manager’ın temel operasyon listesini raporlaması. Uygulama içi basit tarih/durum filtreleri vardır; web panel, export, analitik altyapı ve custom role designer yoktur.

## Koleksiyonlar / ekranlar
`users`, `roles`, `permissions`; raporlar `machines`, `fault_reports`, `work_orders`, `maintenance_plans`, `maintenance_records`. Ekran 7 User Management, 8 User Detail/Edit, 9 Role & Permission, 22 Reporting; ayrıca 23 Settings.

## Yetki / akış
Yalnız Admin kullanıcıyı aktive/deaktive eder, role atar ve katalog açıklamalarını düzenler. Manager iş emri için Technician seçebilir ancak user create/role değiştiremez. Dört sabit rol silinemez veya beşinci rol eklenemez. Admin/Manager role kapsamlı rapor listesi/özetini tarih ve durumla filtreler; diğer roller yalnız kendi iş/arıza kapsamı görür.

## Kurallar / doğrulama
Rol değişikliği Auth UID ile eşleşen user belgesinde Admin-only; self-update reddedilir. Kullanıcı listesinde e-posta ve kişisel veri yalnız iş ihtiyacı kadar. Rapor sayıları Firestore’dan; filtre sorgusu Rules ile uyumlu, sayfalı ve indexli olmalı. Kullanımda rol/permission hard-delete edilmez.

## Hatalar
Admin olmayan update, yanlış/eksik seed rolü, disabled kullanıcıya atama, query index yok, dönem sonucu boş veya Firestore limit/ağ hatası. Rol seed eksikse varsayılan ayrıcalık verilmez.

## Kabul ve test
FR-ADMIN-001/FR-REPORT-001: admin-only role changes, Manager assignment-only, dört rol, filtreli gerçek-data rapor ve hatalı yetki reddi. TEST-ADMIN-01/02, TEST-REPORT-01. P11/P12.

## Bağımlılıklar
P03 users/role kaydı, P04 Rules/router; rapor ekranı operasyon modülleri P06–P10 verilerine dayanır.
