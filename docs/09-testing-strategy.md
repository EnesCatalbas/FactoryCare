# 9. Test stratejisi

Testler geliştirme sırasında prompt bazında, son günlerde entegre akış olarak yapılır. Öncelik: rol atlama ve veri bütünlüğü, sonra başarılı temel akış, sonra görsel durumlar. Firebase Emulator kullanılabiliyorsa Auth/Firestore Rules senaryolarını izole et; kurulumu 14 günlük plana sığmazsa Rules Playground/ayrı deneme projesiyle negatif senaryoları doğrula ve yöntemi raporla. Canlı üretim verisi üzerinde test yapılmaz. Mock yalnız widget preview/unit testte olabilir, son uygulama kaynağı değildir.

| Test ID | Kontrol |
|---|---|
| TEST-AUTH-01 | Kayıt, giriş, çıkış, reset; Auth hataları ve yüklenme |
| TEST-AUTH-02 | Yeni UID yalnız Operator profili oluşturur; bozuk profil güvenli yönlenir |
| TEST-SEC-01 | Self-register Admin/Manager/Technician role denemesi reddedilir |
| TEST-SEC-02 | Operator self role/status değişimi ve başka user read/write reddedilir |
| TEST-SEC-03 | Technician başka kişinin atanmış olmayan iş emrini read/update edemez |
| TEST-SEC-04 | Operator yalnız kendi arıza sorgusunu okuyabilir; geniş sorgu reddedilir |
| TEST-ADMIN-01 | Admin rol atar/deaktive eder; Manager bunu yapamaz |
| TEST-ADMIN-02 | Dört sistem rolü sabit; normal kullanıcı rol/permission yazamaz |
| TEST-MACHINE-01 | Makine geçerli hat/kategori ister; bağlı kayıtlı makine silinmez |
| TEST-DEF-01 | Tanımı yalnız Admin ve yalnız devre dışıyken siler, devre dışı tanıma yeni referans verilemez (`rules.test.mjs`); kullanılan tanım nedeniyle birlikte korunur, onay istenir (`definitions_test.dart`); gerçek sorgularla silme (`app_flow_test.dart`, 11) |
| TEST-FAULT-01/02 | Operator bildirim açar/kendi kaydı görür; yabancı kayıt gizli, Manager durumu yönetir |
| TEST-PHOTO-01 | Fotoğraf yetkisi, boyutu ve adedi Rules’ta sınırlıdır (`rules.test.mjs`); arıza fotoğraftan önce kaydedilir, başarısız gönderim yinelenir, liste fotoğraf okumaz (`fault_photo_test.dart`); küçültme ve rol erişimi Android’de çalışır (`integration_test/fault_photo_test.dart`) |
| TEST-WORK-01/02 | Manager atar; Technician durum geçişi yapar, yabancı assignee veya eksik completion reddedilir |
| TEST-MAINT-01 | Geçerli işten bakım kaydı eklenir; geçmiş silinemez ve plan tarihi tutarlı ilerler |
| TEST-INV-01/02 | Giriş/çıkış bakiyeyi günceller; yetersiz stok ve eşzamanlı eksi stok transaction’ı reddedilir |
| TEST-DASH-01 | Kart sayaçları gerçek Firestore ve rol kapsamından türetilir |
| TEST-REPORT-01 | Tarih filtresi ve role kapsamı korunur; boş aralık boş durumu gösterir |
| TEST-DATA-01 | Referanslı master deaktive edilir; operasyon geçmişi fiziksel silinmez |
| TEST-PERF-01 | Cihazdaki kopya hemen gösterilir, sunucu yanıtı onun yerine geçer; yetki reddi, devre dışı hesap ve rol değişimi uygulanır (`local_copy_test.dart`); sayfa açılış süreleri (`performance_test.dart`) |
| TEST-UI-01 | Her 24 hedef ekran: Y/B/H/başarı, küçük Android layout ve Türkçe etiketler |

## İzlenebilirlik kısa matrisi
`02-functional-requirements.md` gereksinim → modül → ekran → koleksiyon → prompt → test bağlantısının ana tablosudur. Eşlemeler: AUTH→Auth/P03/TEST-AUTH+SEC; Dashboard→P05/TEST-DASH; Machine→P06/TEST-MACHINE; Fault→P07/TEST-FAULT+SEC; Fault photos→P18/TEST-PHOTO; Work→P08/TEST-WORK+SEC; Maintenance→P09/TEST-MAINT; Inventory→P10/TEST-INV; admin/report→P11/P12/TEST-ADMIN/REPORT; Security/schema→P02/P04/P13/TEST-SEC+DATA. UI ekran durumları TEST-UI-01 ile ekran listesi 07’ye bağlanır.

## Tamamlama ölçütü
Değişen modül testleri, ilgili Rules negatif testi ve en az bir gerçek Auth→Firestore uçtan uca akış raporlanır. Android cihaz/emülatörde layout, klavye, geri gezinme, internet hatası gözden geçirilir. Test edilemeyen durum açıkça “çalıştırılmadı” diye yazılır; test sonucu uydurulmaz. Son prompt, kalan bilinen açıkları ve dosyaları listeler.

## P13 doğrulama durumu
| Katman | Nerede | Kapsadığı testler |
|---|---|---|
| Widget/birim | `factorycare/test/` | TEST-AUTH, ADMIN, MACHINE, FAULT, WORK, MAINT, INV, DASH, REPORT, UI (küçük ekran, Y/B/H) |
| Rules (emülatör) | `factorycare/firestore-tests/` | TEST-SEC-01–04, ADMIN, DATA, INV negatifleri |
| Uçtan uca (Android + Auth/Firestore emülatörü) | `factorycare/integration_test/` | Ana akış, rol kapsamları ve rol başına bütün hedef ekranlar |

Çalıştırma: `firebase-setup.md` §3. Çalıştırılmadı: fiziksel cihaz, bağlantı kesintisi, eşzamanlı iki cihazla stok yarışı, parola sıfırlama e-postası, canlı Firebase projesi.
