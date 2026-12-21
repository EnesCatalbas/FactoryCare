# Dashboard modülü

## Amaç ve kapsam
Giriş yapan kişinin işine uygun operasyon durumunu tek ekranda görmesini ve ilgili modüle gitmesini sağlar. Küçük metrik kartları, kısa son kayıt listeleri ve kısayollar kapsamda; özel analitik altyapı, push notification ve grafik paketi yoktur.

## Koleksiyonlar / ekranlar
`machines`, `fault_reports`, `work_orders`, `maintenance_plans`, `maintenance_records`; ekran 5 ve ilişkili hedefler 10, 13, 16, 18, 22.

## Rol ve iş akışı
Admin tüm operasyon kapsamını; Manager operasyon kapsamını; Technician kendine atanmış işler ve ilgili bakımları; Operator kendi arızaları ve yetkili makine sayısını görür. Dashboard mount’ta sınırlı ve filtreli sorgular yürütür; karta dokunma ilgili listeyi uygun filtreyle açar.

## İş kuralları / doğrulama
Gösterilecek sayımlar veritabanından gelir, mock değildir; query’ler role/owner/assignee kapsamına uyar, gereksiz live listener yoktur. “Pending maintenance” aktif ve due olan planlardan, “completed” seçilen sınırlı dönem `maintenance_records` sayısından hesaplanır. Verinin bulunmaması sıfırdır; sorgu hatası sıfır diye maskelenmez.

## Hatalar
Kısmi koleksiyon okuma başarısızsa kart/son kayıt bölümü hata durumunu ayrı gösterebilir; yetki reddi farklı kapsamda sorguya düşülerek atlatılmaz. Yüklenme sırasında tekrar sorgu spam’i engellenir.

## Kabul ve test
FR-DASH-001: altı metrik (makine, açık arıza, açık iş, pending bakım, tamamlanmış bakım, kritik arıza), rol bazlı görünürlük, Türkçe yükleniyor/boş/hata ve deep navigation. TEST-DASH-01 ve TEST-SEC-04. Prompt P05.

## Bağımlılıklar
Auth/role profili (P03), ortak repository/provider ve router (P04), makineler (P06) ve operasyon akışları (P07–P10).
