# Doğrulama ve kapsam kuralları

Kendi promptu yoktur; modül ve ekran promptlarına bağlam olarak eklenir.

## Doğrulamalar ve atomiklik
Gerekli metinler trim edilip boş olamaz; kodlar kendi kapsamlarında benzersiz olmalıdır. Öncelik `low|normal|high|critical`; arıza durumları `open|triaged|in_progress|resolved|closed|cancelled`; iş emri `open|assigned|in_progress|completed|cancelled`. Bitiş tarihi başlangıçtan önce olamaz; süre ve stok negatif olmaz. Client validation kullanıcı deneyimidir, Rules enforcement değildir. Referanslar yazma öncesi doğrulanır; kritik transaction’da mevcut rol, atama ve bakiye yeniden okunur. Bir transaction başarısızsa ne bakiye ne hareket yarım yazılır.

### Ekrana göre değişen sınırlar
Aynı alanın sınırı iki ekranda farklıdır. Uygulama böyle çalışır; promptlardaki değerleri kendiliğinden eşitleme.

| Alan | Bir ekran | Diğer ekran | Sonuç |
|---|---|---|---|
| Ad soyad | Kayıt ve profil 1–80 (P-3.1) | Admin düzenleme 2–80 (P-11.1) | Tek harfli adı Admin, düzeltmeden kaydedemez |
| Telefon | Profil ≤20 (P-3.1) | Admin düzenleme ≤30 (P-11.1) | Admin daha uzun değer girerse kullanıcı, kısaltmadan profilini kaydedemez |
| Ünvan / görev (`jobTitle`) | Profil ≤60 (P-3.1) | Admin düzenleme ≤80 (P-11.1) | Telefonla aynı |
| Depo adı / kodu | Tanımlar ≤100 / ≤30 (P-6.3) | Stok ekranı ≤80 / ≤20 (P-10.1) | Uzun değer yalnız Tanımlar ekranından girilir |

## Yetki ve kapsam
`Security/Authorization.md` tek yetki kaynağıdır. UI kontrolü yardımcıdır, Firestore Rules zorunludur. Filtre arayüzü güvenlik sınırı sayılmaz. Rapor/özet yalnız kullanıcının okuyabildiği belge kümesinden üretilir. Uygulama çapında çok fabrika izolasyonu MVP gereksinimi değildir; bu kapsam genişletilirse kurallar/sorgular ayrıca tasarlanmalıdır.
