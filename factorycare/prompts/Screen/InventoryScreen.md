# 10 – Stok ekranları

Modül: [base.md](../Modules/Inventory/base.md), [authz.md](../Modules/Inventory/authz.md). Ekran numaraları: [Navigation.md](Navigation.md). Görsel kurallar: [Design.md](Design.md).

**Amaç:** Parça ve stok durumunu göstermek, hareketleri hatasız girmek.

**Bağlam:** P-10.1–P-10.3, P-9.5 `PagedFooter`, P-16 bileşenleri.

## Ekranlar
| # / ekran | Amaç; rol |
|---|---|
| 20 Spare Parts & Inventory | Parça/bakiye; Admin/Manager edit, Tech read |
| 21 Stock Movement | Giriş/tüketim; Manager/Admin veya assigned Tech consumption |

## Promptlar

### P-10.5 – Parça listesi ve depolar
```text
inventory_screen.dart (/inventory?low=true): "Ara (ad veya kod)" (searchKey ile istemcide), "Eşik altı" seçimi, "Stok
hareketleri";
Admin/Manager'da "Depolar" ve "Parça ekle". RecordCard: kod, ad, "Mevcut: … • Eşik: …", StockChip (Eşik altı turuncu, Yeterli
yeşil), "Pasif" rozeti.
inventory_widgets.dart: StockChip, movementColor, movementSummary ("Stok girişi: +5 adet • Bakiye: 12 adet"; çıkış −, düzeltme ±),
WarehousesDialog (depo listesi, aktif/pasif anahtarı, Depo adı *, Depo kodu *, Konum, "Depo ekle").
```

### P-10.6 – Parça detayı ve formu
```text
part_detail_screen.dart (/inventory/:id): "Mevcut stok" ve eşik kartı, eşikte "Bu yalnız bir uyarıdır; otomatik sipariş
oluşturulmaz."
bandı, kod, açıklama, son 5 hareket, "Tüm hareketleri gör". Admin/Manager: "Stok girişi" (aktif parçada), "Stok çıkışı",
"Düzeltme", "Düzenle", "Pasifleştir" / "Aktifleştir".
part_form_screen.dart (/inventory/new, /inventory/:id/edit): "Parça bilgileri" (Parça adı *, Parça kodu *, Birim *),
"Stok ayarları"
(Yeniden sipariş eşiği *, Varsayılan depo), Açıklama. Miktar alanı yoktur; başlangıç stoğu hareketle girilir.
```

### P-10.7a – Stok hareketi formu
```text
movement_form_screen.dart (/inventory/movements/new?partId=&workOrderId=&type=):
- Hareket türü * (Technician'da gizli, hep çıkış), Yedek parça * (aktif olanlar ve bağlantıdan gelen; partId
  bağlantıdan geldiyse seçim değiştirilemez), mevcut stok,
  Depo * (yalnız aktif; parçanın deposu, yoksa tek depo varsa o seçili gelir), düzeltmede Artır/Azalt,
  Miktar (birim) *, "İşlem sonrası stok: …" veya yetersiz uyarısı, Not (düzeltmede "Gerekçe *").
- Technician iş emrisiz açarsa form yerine iş emirlerine yönlendiren ekran çıkar. İş, Technician için başlamış veya
  tamamlanmış değilse, yönetici için iptal edilmişse kayıt engellenir.
- Ekranda görülen bakiye expectedBalance olarak gider; değiştiyse hata gösterilir ve güncel bakiye yüklenir.
- "Hareketi kaydet"; başarıda iş emrine veya parçaya döner.
```

### P-10.7b – Stok defteri
```text
movement_list_screen.dart (/inventory/movements?partId=&workOrderId=): satırda tür simgesi, parça adı, hareket özeti,
zaman, not ve varsa "İş emri" bağlantısı. Üstte "Yedek parça" bağlantısı ve kaldırılabilir filtreler. Düzenleme ve
silme yoktur.
```

## Bölüm sırası
Yukarıdan aşağıya. Koşulu sağlanmayan bölüm hiç gösterilmez.

**Parça detayı:** geri bağlantısı "Parça listesi" → başlık → stok ve "Pasif" rozetleri → eşik uyarısı → işlem hatası → "Mevcut stok" ve eşik kartı → kod ve açıklama → yönetici düğmeleri (Stok girişi, Stok çıkışı, Düzeltme, Düzenle, Pasifleştir veya Aktifleştir); teknisyende bunların yerine açıklama → "Son hareketler" → "Tüm hareketleri gör".

**Stok hareketi formu:** geri bağlantısı "Geri" → başlık "Stok hareketi" → iş emri başlığı → engel uyarısı → işlem hatası → Hareket türü → Yedek parça → mevcut stok → Depo → Artır/Azalt → Miktar → işlem sonrası stok → Not veya Gerekçe → defter notu → altta sabit "Hareketi kaydet".

## Ekran metinleri
Metinler aynen kullanılır; `{…}` yerine değer gelir. Burada olmayan ortak metinler: [Design.md](Design.md), "Ortak metinler".

| Ekran / durum | Metin |
|---|---|
| Parça listesi: yükleniyor / boş / filtrede boş | `Yedek parçalar yükleniyor...`<br>`Henüz yedek parça kaydı yok.`<br>`Filtreye uygun yedek parça bulunamadı.` |
| Depolar penceresi | `Henüz depo yok. Stok girişi için önce depo ekleyin.`<br>`Depo eklendi.`<br>`Kapat` |
| Parça detayı ve formu: yükleniyor / yok | `Parça yükleniyor...`<br>`Yedek parça bulunamadı.`<br>`Listeye dön` |
| Parça detayı: eşik uyarısı | `Stok eşik seviyesinde veya altında ({miktar} / {eşik} {birim}). Bu yalnız bir uyarıdır; otomatik sipariş oluşturulmaz.` |
| Parça detayı: başarı | `Parça pasifleştirildi.`<br>`Parça aktifleştirildi.` |
| Parça detayı: teknisyen | `Parça kullanımı, atanmış iş emri ekranından kaydedilir.` |
| Parça detayı: son hareketler | `Son hareketler`<br>`Stok hareketleri alınamadı.`<br>`Bu parça için henüz stok hareketi yok.` |
| Parça formu: başlıklar ve başarı | `Yeni yedek parça`<br>`Parçayı düzenle`<br>`Yedek parça kaydedildi.` |
| Parça formu: yardım | `Örn. adet, kg, litre`<br>`Stok bu değere inince yalnız uyarı gösterilir.`<br>`Başlangıç stoğu parça oluşturulduktan sonra "Stok girişi" ile eklenir.` |
| Hareket formu: iş emrisiz teknisyen | `Parça kullanımı, size atanmış bir iş emri ekranından kaydedilir.`<br>`İş emirlerine git` |
| Hareket formu: iş emri başlığı | `İş emri: {başlık}` |
| Hareket formu: engel | `Bu iş emrinde şu an parça kaydedilemez (durum: "{durum}").` |
| Hareket formu: seçimler | `Parçalar yükleniyor...`<br>`Parça seçin.`<br>`Depolar yükleniyor...`<br>`Aktif depo yok; önce depo ekleyin.`<br>`Depo seçin.` |
| Hareket formu: yetersiz stok | `Stok yetersiz: bu işlem bakiyeyi eksiye düşürür.` |
| Hareket formu: not ve başarı | `Kayıtlı hareketler değiştirilemez veya silinemez; hata varsa ters yönde düzeltme hareketi yapılır.`<br>`Stok hareketi kaydedildi.` |
| Defter: yükleniyor / boş / filtrede boş | `Stok hareketleri yükleniyor...`<br>`Henüz stok hareketi yok.`<br>`Filtreye uygun stok hareketi bulunamadı.` |
| Defter: filtre etiketleri | `Seçili parça`<br>`Seçili iş emri` |

## Kabul Kriterleri
- **AC-10.6** Bakım kaydı kullanılan parçaları listeler ve bağlar. Test: `inventory_test.dart`

## Kapsam Dışı
Barkod okuma, sayım modu, grafik.

## Çıktılar
`lib/features/inventory/presentation/`
