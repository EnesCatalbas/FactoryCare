# 5. UI/UX rehberi

## Görsel dil
Material 3 tabanlı, Türkçe, sade ve endüstriyel bir arayüz. Palet (`lib/app/app_theme.dart`):

| Kullanım | Renk |
|---|---|
| Lacivert: üst çubuk, vurgu | `#17324D` |
| Mavi (primary): düğme, bağlantı, seçim | `#1F5FA8` |
| Turuncu: uyarı, yüksek öncelik, “Arıza bildir” | `#A24E00` |
| Kritik/kırmızı | `#B3261E` |
| Bakım/başarı yeşili | `#1F6B4A` |
| Arka plan / kart / kart kenarlığı | `#F4F6F8` / `#FFFFFF` / `#D5DCE3` |
| Metin / ikincil metin | `#16202B` / `#52606D` |

Kartlar gölgesiz, 1dp kenarlıklı ve 12dp köşelidir; düğme ve alanlar 8dp, durum rozetleri 6dp köşelidir. Liste satırları ortak `RecordCard`, durum ve öncelik ortak `StatusBadge` ile gösterilir; rozet tıklanabilir görünmez. Kart solundaki renk şeridi yalnız ek vurgudur. Renk tek başına durum anlatmaz; ikon ve metin etiketi de gösterilir. Kontrast, okunabilir tipografi, 8dp tabanlı boşluk, dokunma alanı ve küçük Android ekranlarında kaydırma gözetilir.

**Dil:** Uygulama `tr_TR` yerel ayarıyla çalışır (`flutter_localizations`, Flutter SDK). Bu ayar olmadan Roboto “fi” harflerini i’nin noktası olmadan birleştirir ve takvim gibi hazır bileşenler İngilizce görünür. Büyük/küçük harf ve arama işlemlerinde Dart’ın `toLowerCase/toUpperCase` yerine `lib/core/text/turkish.dart` kullanılır (ı/I, i/İ); e-posta ve A-Z kodlar hariçtir.

## Ekran düzeni
Giriş sonrası role göre gezinme; üst bölümde başlık, arama/filtre, listelerde kart veya kompakt satır, detayda belirgin durum/öncelik ve birincil işlem. Formlarda zorunlular açıkça işaretlenir, seçimler serbest metin yerine uygun Firestore kaydından yapılır. Silme yerine devre dışı bırakma veya iptal için açıklamalı onay diyaloğu kullanılır. Kritik işlemlerde sonuç ve stok bakiyesi açıkça görünür.

## Ortak kalıplar
- **Liste filtreleri:** açılır alanlar yerine “Durum: Tümü” biçiminde düğmeler (`FilterMenu`); seçenekler alt sayfada açılır.
- **Detay ve formlar:** ana eylem (formda kaydet, iş emrinde başlat/tamamla) altta sabit durur (`ActionBarLayout`); görünmeyen bir alan hatası veya hata bandı kendiliğinden görünüme kaydırılır. Formlar başlıklı bölümlere ayrılır.
- **Yaşam döngüsü:** arıza ve iş emri detayında aşama çubuğu ve sıradaki aşama gösterilir (`StatusSteps`). Bakım geçmişi zaman çizgisi olarak listelenir.
- **Marka:** amblem dişli, anahtar ve onay işaretinden oluşur; uygulama içinde yazısız şekil (`BrandEmblem`) açık zemin üzerinde, adın yanında veya üstünde kullanılır.
- **Giriş ekranları:** ortalanmış amblem ve “FactoryCare” adı, altında sade form alanları.
- **Başarı/hata bildirimi:** sabit eylem düğmesini kapatmayacak yükseklikte yüzen snackbar.

## Durum bileşenleri
- **Yükleniyor:** içerik alanında progress/skeleton ve mümkünse tekrar tetiklemeyen durum.
- **Boş:** bu filtrede kayıt olmadığını belirten Türkçe metin; yalnız yetkili role oluşturma CTA’sı.
- **Hata:** kısa açıklama, tekrar dene; yetki reddinde erişim gerekçesi ve güvenli geri dönüş.
- **Başarı:** işlem sonrası snackbar/inline onay, ardından uygun detay/listeye dönüş.
- **Bağlantı/Firestore:** eski ekrandaki veriyi sonsuza dek güncelmiş gibi sunma; başarısız yazmayı “kaydedildi” gösterme.

Dashboard önce rolün ana eylemini (“Arıza bildir”, teknisyende “İşlerimi aç”), sonra “Öncelikli” göstergeleri (kritik ve açık arıza; teknisyende açık iş emri ve bekleyen bakım), sonra “Genel durum” göstergelerini gösterir. Toplamda toplam makine, açık arıza, açık iş emri, yaklaşan bakım, tamamlanan bakım ve kritik arıza yer alır. Yetkisiz sayaç ve kişisel veri sorgulanmaz. Grafik altyapısı/analitik kütüphanesi eklenmez; küçük metrik kartları ve tarih aralıklı liste özetleri yeterlidir. Ekranların rol, eylem ve durum matrisi `07-navigation-and-screen-flow.md`’dedir.
