# 10. geliştirme planı

Her gün sonunda çalışan ve gözden geçirilebilir küçük artış hedeflenir. Kritik yol: Firebase/Auth/Rules → veri ve routing iskeleti → makine/arıza → iş emri → bakım/stok → entegrasyon/güvenlik.

| Gün | Claude Code işi | Bağımlılık / kabul |
|---|---|---|
| 1 | P01 proje keşfi, Android hedef ve repo durumu | Mevcut starter korunur; yapı ve başlangıç build durumu raporlanır |
| 2 | P02 Firebase proje bağlantısı ve Spark sınırı | Auth/Firestore etkin, bağlantı çalışır, Storage yok, Rules taslak/kapalı güvenli başlangıç |
| 3 | P03 Auth, profil, public Operator kayıt ve Rules | TEST-AUTH, self-role negatif test; kritik yol |
| 4 | P04 ortak model/exception, Riverpod, GoRouter, tema, kurallar temeli | korumalı route ve ortak UI durumları çalışır |
| 5 | P05 Dashboard | gerçek sorgular/rol kapsamı ve boş durum |
| 6 | P06 fabrika/hat/kategori minimum referans akışı ve makine CRUD | makine seçilebilir; doğrulama ve rules |
| 7 | P07 arıza açma, liste, detay ve yetki | Operator sahiplik / Manager liste |
| 8 | P08 iş emri, teknisyen atama, durum geçişi | arızadan işe ve atanan iş sınırına kadar |
| 9 | P09 bakım planı/kaydı | iş tamamlanması ve geçmiş korunur |
| 10 | P10 yedek parça/depo/stok hareketi transaction | eksi bakiye reddedilir; kritik veri bütünlüğü |
| 11 | P11 Admin kullanıcı, dört rol ve erişim yönetimi | ilk Admin Console üzerinden; Manager rol değiştiremez |
| 12 | P12 sınırlı raporlama ve 23 route gözden geçirme | role filtreli Firestore; grafik/analytics yok |
| 13 | P13 Rules, entegrasyon ve Android cihaz testleri | auth→fault→work→maintenance→stock ana akış; güvenlik negatifleri |
| 14 | P13 son stabilizasyon, düzeltme ve teslim raporu | build/Android smoke test, kalan issue listesi, akademik Storage istisnası |

## Zaman yönetimi
Gün 2–4 Firebase kurulumu ve veri iskeleti kritik yoldur; gecikirse ilk kesilecekler cilalı animasyon, geniş rapor filtresi ve ikincil ayar ayrıntılarıdır. Yetkilendirme, arıza/iş emri ve stok bütünlüğü kesilmez. Gün 6 referans kayıtları elle Console’da seed edilebilir; bunun belgelenmesi gerekir. Firestore okuma bütçesi için dashboard ve listelerde sınırsız stream/sonsuz sorgu yoktur. Her gün bir ana prompt; prompt sonrası kısa çıktı kontrolü.
