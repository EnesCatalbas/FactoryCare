# 3. Teknik mimari

## Uygulama düzeni
Flutter uygulaması `factorycare/lib/` altında feature-first tutulur: `app/` başlangıç, tema ve sağlayıcılar; `core/` sabitler, hata türleri, route ve ortak widget’lar; `features/{auth,dashboard,machines,faults,work_orders,maintenance,inventory,users,reporting}/` ekran, model, provider ve gerektiğinde repository’ler; `shared/` gerçekten ortak model ve Firebase erişim yardımcıları. Başlangıç yapısı incelenmeden dosya taşınmaz.

## Veri akışı
Widget → Riverpod provider/notifier → modül repository’si → Firebase Auth/Firestore SDK. Repository, sorgu/transaction ve model dönüşümünü kapsar; servis yalnız ortak SDK işlemi varsa eklenir. Bir metodu sadece ileten katman eklenmez. Firestore şeması `04` dosyasındaki 15 koleksiyonla sınırlıdır. ID’ler string belge kimliği, tarih alanları Firestore Timestamp, sayısal stok ve miktar değerleri sayıdır. UI, role göre menü gösterse de erişim kararını Rules verir.

## Başlatma ve gezinme
Firebase, uygulama açılırken `FirebaseStartupGate` içinde platform ayarıyla başlatılır; hata görünür ve yeniden denenir; konfigürasyon dosyaları gerçek proje sahibinden gelir ve repoya gizli anahtar/kimlik bilgisi eklenmez. Riverpod kök kapsamı Auth akışını sağlar. GoRouter; splash, public auth, giriş sonrası korumalı yönlendirme ve rol bazlı görünür destinasyonları yönetir. Oturum/rol bilinmeden korumalı sayfa açılmaz. Uygulama, oturumu açık kalmış kullanıcıyla başlarken cihazdaki profil kopyasıyla açılır ve sunucudaki profil gelince onu uygular (ayrıntı `prompts/Security/Authentication.md`); çıkışta auth sayfasına dönülür.

## İlk açılış hızı
- Liste ve detay sayfaları Firestore SDK’nın cihazdaki kopyasını hemen gösterir; aynı anda sunucu sorgusu çalışır ve sonucu her zaman kopyanın yerine geçer (`core/data/local_copy.dart`). Kopya yoksa veya boşsa yükleniyor durumu kalır; boş liste yalnız sunucu yanıtıyla gösterilir.
- Yetki reddinde kopyadan gelen kayıtlar ekrandan kaldırılır. Bağlantı hatasında kalır ve “eski olabilir” uyarısı gösterilir.
- Düzenleme formları, pano sayaçları ve raporlar kopyayı kullanmaz.
- Makine/parça adları, makine seçenekleri ve teknisyen listesi son kullanımdan sonra 5 dakika bellekte tutulur; ilgili kayıt bu cihazda değişince veya oturum/rol değişince yenilenir. Seçimler kaydederken sunucuda yeniden doğrulanır.

## Hata ve form yaklaşımı
E-posta, zorunlu metin, uzunluk, tarih sırası, referans seçimi, enum durumları ve pozitif stok miktarı UI’da doğrulanır. Aynı yetki ve kritik veri kuralları Rules/Firestore transaction içinde tekrar doğrulanır. Firebase hataları kullanıcıya Türkçe, işlem yapılabilir mesaj; loglarda kişisel veri sızdırmadan teknik bağlam verir. Her ekran yükleniyor, boş, hata ve başarı hallerini taşır.

## Spark ve backend kararı
MVP yalnız Firebase Authentication ve Cloud Firestore kullanır; Firebase Storage yoktur; tek dosya türü olan arıza fotoğrafı Firestore’da saklanır (aşağıda). Storage için güncel Firebase şartları Blaze faturalandırması ister. Firestore’un yayımlanan Spark serbest kotası bir veritabanı başına 1 GiB, günde 50.000 okuma, 20.000 yazma, 20.000 silme, ayda 10 GiB dışa aktarım olarak listelenir. Auth tarafında yayımlanan limitler arasında saatte/IP başına 100 yeni hesap ve günde 150 parola sıfırlama e-postası vardır; limitler ve abuse kontrolleri değişebilir. Bunlar limit aşımı/diğer hizmetler için sıfır maliyet garantisi değildir. Kullanımdan önce [Firestore kotaları](https://firebase.google.com/docs/firestore/quotas), [Firestore fiyatlandırması](https://firebase.google.com/docs/firestore/pricing), [Auth limitleri](https://firebase.google.com/docs/auth/limits) ve [Storage plan şartları](https://firebase.google.com/docs/storage/faqs-storage-changes-announced-sept-2024) yeniden kontrol edilmelidir. Blaze gerektiren fonksiyon, depolama veya harici servis MVP’ye eklenmez.

## Arıza fotoğrafları
Cloud Storage Spark’ta kullanılamadığından fotoğraflar Firestore’da, `fault_reports/{id}/photos/{1-3}` altında ayrı belgelerdir.
- **Seçme:** `image_picker` kamera veya galeriyi açar; ek Android izni istenmez.
- **Küçültme:** `PhotoShrinker.kt` fotoğrafı arka planda en çok 1280 piksel ve 200 KB’lık, dik duran JPEG’e çevirir. Konum dahil EXIF bilgisi kalmaz. Rules üst sınırı 300 KB’dır.
- **Gönderme:** Önce arıza kaydedilir, fotoğraflar ardından tek tek gönderilir. Sayfadan çıkmak gönderimi durdurmaz; başarısız olan tekrar denenir. Uygulama kapanır ve fotoğraf hiç ulaşmazsa bildiren, arıza açıkken yeniden seçebilir.
- **Okuma:** Liste, pano ve raporlar fotoğraf okumaz; adet `photoCount` alanındadır. Detay sayfası açıldıktan sonra yüklenirler. Fotoğraf değişmediğinden cihazdaki kopya varsa sunucuya gidilmez.
- **Kota:** 200 KB ile 1 GiB yaklaşık 5.000 fotoğraf, ayda 10 GiB yaklaşık 50.000 indirmedir; alan diğer kayıtlarla ortaktır. Kota dolarsa ilgili Firestore işlemleri bütün uygulamada durabilir.

## Çevrimdışı ve ölçek
Firestore SDK’nın temel önbelleği dışında karmaşık offline eşitleme ve çakışma çözümü yoktur. Stok için tek belgeyi okuma-değiştirme transaction’ı, aynı stok kaydı ve hareket oluşturma birlikte yapılır. Bu, MVP düzeyinde tutarlılık sağlar; yüksek eşzamanlılıkta tasarım yeniden değerlendirilir.
