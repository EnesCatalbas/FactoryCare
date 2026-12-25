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

## P11 uygulama notları (uygulandı)
- Ekranlar (yalnız Admin): `/users` (rol/durum filtreli sayfalı liste; listede yalnız ad, rol, durum, görev — e-posta/telefon yalnız detayda), `/users/:uid` (ekran 8 detay), `/users/:uid/edit` (ad, görev, telefon, fabrika, bölüm, rol, durum), `/roles` (ekran 9: dört sabit rol + izin kataloğu).
- Rol ataması ve pasifleştirme onay penceresiyle yapılır; e-posta ve UID değişmez. Kendi rolünü/durumunu değiştirme Rules'ta ve arayüzde reddedilir (Admin dahil). Kullanıcılar silinmez, pasifleştirilir. Düzenleme transaction'da `updatedAt` sürümünü karşılaştırır; başka biri güncellediyse yazılmaz ("Güncel bilgileri yükle").
- Rol/izin tanımları yalnızca açıklamadır ve yetki kaynağı değildir: erişimi `users.roleId` + Rules belirler. Rules artık tam dört rol kimliğine izin verir, `isSystem=true` zorunlu, rol ve izin tanımı silinemez. Eksik tanımlar Admin "Eksik tanımları oluştur" ile sabit kimliklerle tohumlanır; var olanın üzerine yazılmaz ve hiçbir kullanıcıya yetki vermez (seed eksikse varsayılan ayrıcalık yoktur).
- Manager yalnız aktif Technician sorgusunu çalıştırabilir (`roleId==technician && status==active`); kullanıcı yönetimi ve rol yazımı yoktur. Firestore Rules alan düzeyinde okuma kısıtlayamadığından bu belge okuması e-posta/telefon alanlarını da içerir; uygulama yalnız ad ve UID'yi kullanır.
- Sınır: kullanıcı listesinde ad araması yüklenen sayfalar üzerinde istemci tarafındadır; rol/durum filtreleri sunucudadır.

## P12 uygulama notları (rapor ekranı, uygulandı)
- `/reports` (ekran 22) salt okunurdur. Admin/Manager: arızalar, iş emirleri, tamamlanan bakım, bakım planları, makineler. Technician: yalnız atanan iş emirleri ve kendi bakım kayıtları. Operator: yalnız kendi arızaları. Sahiplik koşulu sorgunun içindedir; istemcide yetkisiz veri süzülmez.
- Dönem 7/30/90 gün veya özel aralıktır (bitiş günü dahil; varsayılan 30 gün). Alanlar: `reportedAt`, `createdAt` (iş emri), `performedAt`, `nextDueAt`. Planlarda dönem ileriye bakar ve gecikenleri içerir; makinelerde tarih filtresi yoktur (güncel durum).
- Özet, her durum için bir `count()` sorgusudur; liste 20'şer kayıt sayfalanır. Dinleyici, otomatik yeniden deneme, dışa aktarma ve grafik paketi yoktur.
- Boş aralık, sorgu hatasından ayrı gösterilir; hata sıfır sayılmaz. Eksik dizin, kota, ağ ve yetki hatalarının ayrı Türkçe mesajı vardır.
- Bağlantı parametreleri: `section`, `status`, `days`, `from`, `to`. Bakım kaydının ayrı ekranı olmadığından satır bağlı iş emrini, yoksa makineyi açar.
