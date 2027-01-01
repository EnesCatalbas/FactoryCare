# 16 – Tasarım rehberi (UI/UX)

**Amaç:** Sade, endüstriyel ve Türkçe bir görünümü ortak tema ve bileşenlerle kurmak; kayıt türlerini birbirinden ayırt edilir yapmak.

**Bağlam:** P-1 iskelet. Ekran promptlarının tamamı bu bileşenleri kullanır; yeni ekran kendi kartını, rozetini veya bandını yazmaz.

## Renk paleti
| Kullanım | Renk |
|---|---|
| Lacivert: üst çubuk, vurgu | `#17324D` |
| Mavi (primary): düğme, bağlantı, seçim | `#1F5FA8` |
| Turuncu: uyarı, yüksek öncelik, “Arıza bildir” | `#A24E00` |
| Kritik/kırmızı | `#B3261E` |
| Bakım/başarı yeşili | `#1F6B4A` |
| Arka plan / kart / kart kenarlığı | `#F4F6F8` / `#FFFFFF` / `#D5DCE3` |
| Metin / ikincil metin | `#16202B` / `#52606D` |

## Kayıt türleri
| Tür | Simge (`Icons`) | Renk (simge / kutu) |
|---|---|---|
| Makine | `precision_manufacturing_outlined` | `#0B5563` / `#DCF0F3` |
| Arıza | `report_problem_outlined` | `#8A3324` / `#FAE5DF` |
| İş emri | `assignment_outlined` | `#4A3C9A` / `#EBE8FB` |
| Bakım planı | `event_repeat_outlined` | `#7E2A5A` / `#F8E6F0` |
| Bakım kaydı | `build_circle_outlined` | `#7E2A5A` / `#F8E6F0` |
| Yedek parça | `inventory_2_outlined` | `#5C4A1F` / `#F2ECDC` |
| Konum | `factory_outlined` | `#44505C` / `#E8ECF0` |

## Ortak kurallar
- Görünüm sade ve endüstriyeldir; metinler Türkçedir. Ekranlar küçük telefonda ve büyük yazıda kaydırılarak kullanılır.
- Renk tek başına durum anlatmaz; simge ve yazı da gösterilir. Tür rengi yalnız tür simgesinde ve tür adında kullanılır; kırmızı, turuncu ve yeşil durum rozetlerine ayrılır.
- Formda zorunlu alan `*` ile işaretlenir, alanlar başlıklı bölümlere ayrılır, seçimler var olan kayıtlardan yapılır.
- Ana eylem altta sabit durur. Devre dışı bırakma, iptal ve silme onay ister.
- Yükleniyor, boş, hata ve başarı durumları P-1.3 bileşenleriyle gösterilir. Kayıt ekleme düğmesi yalnız yetkili role görünür.

## Ortak metinler
Bütün ekranlarda aynen kullanılır; ekran dosyalarındaki tablolar bunları yinelemez.

| Ekran / durum | Metin |
|---|---|
| Yükleniyor (özel metin yoksa) | `Yükleniyor...` |
| Hata görünümü | `Bir sorun oluştu`<br>`Tekrar dene`<br>`Panele dön` |
| Yetki yok | `Erişim reddedildi`<br>`Bu bölüme erişim yetkiniz yok.`<br>`Rolünüze tanımlı bölümlere gezinme menüsünden ulaşabilirsiniz.` |
| Liste yenilenemedi, eski kayıtlar duruyor | `Liste güncellenemedi; gösterilenler eski olabilir. {hata}` |
| Detay yenilenemedi | `Veriler güncellenemedi; gösterilen bilgiler eski olabilir. {hata}` |
| Liste sonu | `Daha fazla yükle` |
| Filtre | `Tümü`<br>`Filtreleri temizle` |
| Kaldırılabilir etiketin ipucu | `Makine filtresini kaldır`<br>`Plan filtresini kaldır`<br>`Parça filtresini kaldır`<br>`İş emri filtresini kaldır` |
| Onay penceresinde vazgeçme | `Vazgeç` |
| Boş seçim veya tarih; tarihi silme | `Seçilmedi`<br>`Tarihi temizle` |
| Seçenekler yüklenirken / alınamayınca | `Makineler yükleniyor...`<br>`Makine listesi alınamadı. {hata}` |
| Firebase başlatılamadı | `Firebase yapılandırması eksik veya bağlantı kurulamadı. google-services.json dosyasını ve internet bağlantınızı kontrol edip tekrar deneyin.` |

## Promptlar

### P-16.1 – Tema ve ölçüler
```text
lib/core/constants/spacing.dart: Radii (rozet 6, kontrol 8, kart 12), Spacing (4/8/16/24/32, maxContentWidth 480).
lib/app/app_theme.dart: AppColors ("Renk paleti" tablosu; primaryContainer #DCE8F6, outline #74818E), StatusColors
ThemeExtension (success, warning; of(context) yedekli), buildAppTheme().
- Material 3, seed = primary; secondary lacivert; tertiary başarı; error kritik; bütün yüzeyler beyaz, zemin #F4F6F8.
- Üst çubuk lacivert/beyaz, gölgesiz. Kart gölgesiz, kenarlıklı. Alanlar dolgulu, çerçeveli. Düğmeler en az
  64x48. Yazı kalınlıkları: headlineMedium w700; headlineSmall, titleLarge, titleMedium w600; bodySmall 13 ve ikincil renk.
```

### P-16.2 – Kayıt türü, kart ve rozet
```text
lib/core/widgets/record_type.dart: RecordType enum'u ("Kayıt türleri" tablosundaki ad, simge ve renkler), RecordTypeIcon (40,
simge 0,55 kat), RecordHeader (48 simge, tür adı, headlineSmall başlık), RecordLinkTile (36 simge, ok).
lib/core/widgets/record_card.dart: RecordCard: solda tür simgesi; üstte "Tür • açıklama" ve sağda durum; başlık
en çok 3 satır; simgeli soluk bilgi satırları (RecordLine); isteğe bağlı aşama çubuğu; altta rozetler.
lib/core/widgets/status_badge.dart: StatusBadge: %10 saydam zemin, 16'lık simge, w600 etiket; tıklanmaz.
lib/core/widgets/initials_avatar.dart: InitialsAvatar: ilk ve son kelimenin baş harfi, turkishUpper.
```

### P-16.3 – Detay ve form bileşenleri
```text
lib/core/widgets/detail_widgets.dart:
- ActionBarLayout(children, action): içerik kayar, ana eylem altta sabit (en çok 480). Yeni bir ErrorBanner veya
  alan hatası çıkınca ya da eyleme basılınca ilk hata görünüme kaydırılır.
- FormSection(başlık); StageBar(count, current); StatusSteps(stages, current): "Aşama 2/5 • Sırada: İşlemde";
  TimelineEntry(child): solda çizgi ve nokta.
lib/core/widgets/filter_menu.dart: FilterMenu<T>: "Durum: Tümü" düğmesi; seçenekler alt sayfada, seçili satırda
onay işareti; varsayılan dışı seçimde mavi zemin. Seçim kayıtla döner, böylece null değeri de seçilebilir.
```

### P-16.4 – Marka ve uygulama simgesi
```text
lib/core/widgets/brand.dart: BrandEmblem(size) assets/images/emblem.png dosyasını gösterir, ekran okuyucuda yok sayılır.
Amblem: dişli, anahtar ve onay işareti; yazısız; lacivert ve mavi, saydam zemin. Android uyarlanır simgesi:
beyaz zemin (@color/ic_launcher_background), ön plan ve tek renk katman (drawable-*/ic_launcher_foreground.png,
ic_launcher_monochrome.png), eski sürümler için mipmap-*/ic_launcher.png.
mipmap-anydpi-v26/ic_launcher.xml (adaptive-icon: background, foreground, monochrome) ve values/colors.xml
(ic_launcher_background #FFFFFF) dosyalarını yaz. Görselleri kodla çizme; hazır PNG dosyaları bu yollara konur
(prompts/README.md, "Hazır verilen dosyalar").
```

## Kabul Kriterleri
- **AC-16.1** Tema belgelenen paleti kullanır. Test: `core_test.dart`
- **AC-16.2** Teknisyenin menüsünde "Arızalar" yoktur. Test: `shell_test.dart`
- **AC-16.3** Pano her role yalnız kendi göstergelerini verir, kart ilgili listeyi açar. Test: `dashboard_test.dart`
- **AC-16.4** Alt sayfada seçilen filtre listeyi daraltır. Test: `fault_test.dart`, `machine_test.dart`
- **AC-16.5** Teknisyen işi sabit düğmeyle başlatır ve tamamlar; eksik özet bildirilir. Test: `work_order_test.dart`
- **AC-16.6** Ekranlar küçük telefona ve büyük yazıya sığar. Test: `dashboard_test.dart`, `shell_test.dart`
- **AC-16.7** Uygulamada tek amblem kullanılır ve amblemde yazı yoktur. Denetim: gözle.

## Kapsam Dışı
Koyu tema, grafik paketi, özel yazı tipi, animasyon paketi.

## Çıktılar
`lib/app/app_theme.dart`, `lib/core/constants/spacing.dart`, `lib/core/widgets/`, `assets/images/emblem.png`, `android/app/src/main/res/`
