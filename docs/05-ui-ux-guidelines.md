# 5. UI/UX rehberi

## Görsel dil
Material 3 tabanlı, Türkçe, sade ve endüstriyel bir arayüz. Tema önerisi: koyu lacivert `#17324D`, güvenli eylem/primary mavi `#176B87`, bakım/başarı yeşili `#2E7D5B`, uyarı amber `#B96A00`, kritik/kırmızı `#B3261E`, açık arka plan `#F5F7F8`. Renk tek başına durum anlatmaz; ikon ve metin etiketi de gösterilir. Kontrast, okunabilir tipografi, 8dp tabanlı boşluk, dokunma alanı ve küçük Android ekranlarında kaydırma gözetilir.

**Dil:** Uygulama `tr_TR` yerel ayarıyla çalışır (`flutter_localizations`, Flutter SDK). Bu ayar olmadan Roboto “fi” harflerini i’nin noktası olmadan birleştirir ve takvim gibi hazır bileşenler İngilizce görünür. Büyük/küçük harf ve arama işlemlerinde Dart’ın `toLowerCase/toUpperCase` yerine `lib/core/text/turkish.dart` kullanılır (ı/I, i/İ); e-posta ve A-Z kodlar hariçtir.

## Ekran düzeni
Giriş sonrası role göre gezinme; üst bölümde başlık, arama/filtre, listelerde kart veya kompakt satır, detayda belirgin durum/öncelik ve birincil işlem. Formlarda zorunlular açıkça işaretlenir, seçimler serbest metin yerine uygun Firestore kaydından yapılır. Silme yerine devre dışı bırakma veya iptal için açıklamalı onay diyaloğu kullanılır. Kritik işlemlerde sonuç ve stok bakiyesi açıkça görünür.

## Durum bileşenleri
- **Yükleniyor:** içerik alanında progress/skeleton ve mümkünse tekrar tetiklemeyen durum.
- **Boş:** bu filtrede kayıt olmadığını belirten Türkçe metin; yalnız yetkili role oluşturma CTA’sı.
- **Hata:** kısa açıklama, tekrar dene; yetki reddinde erişim gerekçesi ve güvenli geri dönüş.
- **Başarı:** işlem sonrası snackbar/inline onay, ardından uygun detay/listeye dönüş.
- **Bağlantı/Firestore:** eski ekrandaki veriyi sonsuza dek güncelmiş gibi sunma; başarısız yazmayı “kaydedildi” gösterme.

Dashboard; toplam makine, açık arıza, açık iş emri, yaklaşan bakım, tamamlanan bakım ve kritik arızayı gösterir. Yetkisiz sayaç ve kişisel veri sorgulanmaz. Grafik altyapısı/analitik kütüphanesi eklenmez; küçük metrik kartları ve tarih aralıklı liste özetleri yeterlidir. Ekranların rol, eylem ve durum matrisi `07-navigation-and-screen-flow.md`’dedir.
