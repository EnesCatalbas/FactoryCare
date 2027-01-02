# 10. geliştirme planı

Her gün sonunda çalışan ve gözden geçirilebilir küçük artış hedeflenir. Kritik yol: Firebase/Auth/Rules → veri ve routing iskeleti → makine/arıza → iş emri → bakım/stok → entegrasyon/güvenlik.

| Gün | Claude Code işi | Bağımlılık / kabul |
|---|---|---|
| 1 | P-1 proje iskeleti, P-14 Türkçe desteği | Boş proje Android’e derlenir; hata ve durum bileşenleri hazır |
| 2 | P-16 tema ve ortak bileşenler, P-17 kopya kalıbı, P-2 Firebase ve Rules temeli | Auth/Firestore etkin, Storage yok, varsayılan ret |
| 3 | P-3 kayıt, oturum, profil ve Rules | TEST-AUTH, kendi rolünü değiştirme reddi; kritik yol |
| 4 | P-4 router, kabuk ve rol bazlı menü | korumalı rota ve ortak ekran durumları çalışır |
| 5 | P-5 pano | gerçek sorgular, rol kapsamı ve boş durum |
| 6 | P-6 makine ve tanımlar | makine seçilebilir; doğrulama ve Rules |
| 7 | P-7 arıza bildirme, liste, detay ve değerlendirme | Operator sahipliği, Manager listesi |
| 8 | P-8 iş emri, atama ve durum geçişi | arızadan işe ve atanan iş sınırına kadar |
| 9 | P-18 arıza fotoğrafları, P-9 bakım planı ve kaydı | fotoğraf arızayı geciktirmez; geçmiş korunur |
| 10 | P-10 parça, depo ve stok hareketi | eksi bakiye reddedilir; kritik veri bütünlüğü |
| 11 | P-11 kullanıcı, dört rol ve izin tanımları | ilk Admin Console üzerinden; Manager rol değiştiremez |
| 12 | P-12 raporlar, 24 ekranın gözden geçirilmesi | role göre filtreli sorgular; grafik yok |
| 13 | P-13 Rules, indeks ve uçtan uca Android testleri | kayıt→arıza→iş→bakım→stok ana akışı; güvenlik negatifleri |
| 14 | P-15 demo verisi, son düzeltmeler ve teslim | Android denemesi, kalan sorun listesi, Storage istisnası |

## Zaman yönetimi
Gün 2–4 Firebase kurulumu ve veri iskeleti kritik yoldur; gecikirse ilk kesilecekler cilalı animasyon, geniş rapor filtresi ve ikincil ayar ayrıntılarıdır. Yetkilendirme, arıza/iş emri ve stok bütünlüğü kesilmez. Gün 6 referans kayıtları elle Console’da seed edilebilir; bunun belgelenmesi gerekir. Firestore okuma bütçesi için dashboard ve listelerde sınırsız stream/sonsuz sorgu yoktur. Her gün bir ana prompt; prompt sonrası kısa çıktı kontrolü.
