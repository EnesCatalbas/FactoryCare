# 7, 18 – Arıza ekranları

Modül: [base.txt](../Modules/Fault/base.txt), [authz.txt](../Modules/Fault/authz.txt). Ekran numaraları: [Navigation.md](Navigation.md). Görsel kurallar: [Design.md](Design.md).

**Amaç:** Arıza bildirmek, izlemek, değerlendirmek ve fotoğraflarını göstermek.

**Bağlam:** P-7.1–P-7.3, P-18.1–P-18.3, P-16 bileşenleri. Bağlı iş emri bölümü P-8 ile birlikte çalışır.

## Ekranlar
| # / ekran | Amaç; rol |
|---|---|
| 13 Fault Report List | Arızaları izle; Admin/Manager tüm, Operator own; Tech yalnız açıklama görür |
| 14 Fault Report Create | Arıza bildir; Operator, Manager |
| 15 Fault Report Detail | Durum ve iş bağlantısı; ilgili roller |

## Promptlar

### P-7.5 – Arıza listesi
```text
fault_chips.dart: FaultStatusChip (Açık kırmızı; Değerlendirildi, İşlemde turuncu; Çözüldü yeşil; kalanı gri),
FaultPriorityChip (Kritik kırmızı, Yüksek turuncu, Normal mavi, Düşük gri), formatDateTime "gg.aa.yyyy SS:dd",
göreli süre: "Az önce", "{n} dakika önce", "{n} saat önce", "{n} gün önce"; 7 günden eskisi tarih.
fault_list_screen.dart (/faults?status=&priority=&machineId=): FilterMenu "Durum" (Tümü, Aktif (kapanmamış), altı
durum) ve "Öncelik"; makine filtresi kaldırılabilir etiket. RecordCard: süre, başlık, makine; öncelik, durum ve varsa
"{n} fotoğraf" rozeti. "Arıza bildir" düğmesi. Operator ve yöneticide boş metin farklı; Technician'a sorgusuz açıklama.
```

### P-7.6 – Arıza bildirme
```text
fault_create_screen.dart (/faults/new?machineId=): bölümler "Arıza yeri" (Makine *), "Arıza bilgileri" (Başlık *,
Açıklama *, Öncelik *, varsayılan Normal), "Fotoğraflar". Yalnız aktif makineler; bağlantıdan gelen makine seçili
başlar. Altta "Gönder"; işlem veya fotoğraf hazırlığı sürerken gönderilmez, çift dokunuş tek kayıt oluşturur. Başarıda
"Arıza bildirimi oluşturuldu.", fotoğraflar arka planda gönderilir ve detay açılır.
```

### P-7.7 – Arıza detayı ve değerlendirme
```text
fault_detail_screen.dart (/faults/:id): başlık, durum ve öncelik rozetleri, StatusSteps (iptalde yok), makine,
bildirilme, bildiren (kendisiyse "Siz"; yöneticide kullanıcı kimliği), açıklama, çözüm özeti, kapatılma, fotoğraflar, "Makine detayı".
Bağlı iş emirleri: başlık, durum, varsa "Özet: …"; yalnız Admin/Manager karta dokunup açar. Operator sınırlı özeti görür.
Admin/Manager: "İş emri oluştur" → /work-orders/new?faultId= (yalnız aktif arıza) ve "Değerlendirme": Yeni durum
(yalnız izinli geçişler), Öncelik, Çözüldü seçilince "Çözüm özeti *", "Kaydet". Değişiklik yoksa "Değişiklik yapılmadı.".
Başarısız kayıtta eski durum kalır.
```

### P-18.5 – Fotoğraf alanı ve gösterimi
```text
fault_photos.dart: FaultPhotoField (isteğe bağlı, en çok 3; "Fotoğraf çek", "Galeriden seç", kaldırma düğmesi, "Gönderilen
fotoğraf sonradan silinemez." notu; açılınca recover); FaultPhotoSection(faultId, count, canUpload): 96'lık karolar.
Karo durumları: gönderiliyor; "Gönderilemedi. Tekrar dene"; "Açılamadı. Tekrar dene"; "Gelmedi. Yeniden seç" (yalnız
bildiren ve arıza açıkken); "Henüz gelmedi". Dokununca tam ekran, yakınlaştırma ve "Kapat". Liste ekranı fotoğraf okumaz.
Aynı bölüm iş emri detayında, kaynak arızanın fotoğrafları için kullanılır.
```

## Bölüm sırası
Yukarıdan aşağıya. Koşulu sağlanmayan bölüm hiç gösterilmez.

**Arıza detayı:** geri bağlantısı "Arıza listesi" → başlık → durum ve öncelik rozetleri → aşamalar → bilgi kartı (makine, bildirilme, bildiren, açıklama, çözüm özeti, kapatılma) → fotoğraflar → "Makine detayı" → yöneticide "İş emri" ve "İş emri oluştur" → "İş emri durumu" listesi → yöneticide "Değerlendirme" (hata, Yeni durum, Öncelik, Çözüm özeti, "Kaydet").

**Arıza bildirme:** geri bağlantısı "Arıza listesi" → başlık "Arıza bildir" → makine listesi hatası → işlem hatası → Arıza yeri → Arıza bilgileri → Fotoğraflar → altta sabit "Gönder".

## Ekran metinleri
Metinler aynen kullanılır; `{…}` yerine değer gelir. Burada olmayan ortak metinler: [Design.md](Design.md), "Ortak metinler".

| Ekran / durum | Metin |
|---|---|
| Liste: yükleniyor / filtrede boş | `Arızalar yükleniyor...`<br>`Filtreye uygun arıza bulunamadı.` |
| Liste: boş (Operator / yönetici) | `Henüz bildirdiğiniz bir arıza yok.`<br>`Henüz arıza bildirimi yok.` |
| Liste: Technician | `Teknisyenler arıza bildirimlerini atandıkları iş emirleri üzerinden takip eder.` |
| Liste: makine etiketi | `Seçili makinenin arızaları` |
| Detay: yükleniyor / yok | `Arıza yükleniyor...`<br>`Arıza kaydı bulunamadı.`<br>`Arıza listesine dön` |
| Detay: bağlı iş emirleri | `İş emri durumu`<br>`İş emri durumu alınamadı.`<br>`Bu arıza için henüz iş emri açılmadı.` |
| Değerlendirme: durumu değiştirmeme seçeneği | `Değiştirme ({durum})` |
| Değerlendirme: başarı | `Arıza kaydı güncellendi.` |
| Fotoğraf alanı | `İsteğe bağlı, en fazla 3 fotoğraf. Gönderilen fotoğraf sonradan silinemez.`<br>`{n}. fotoğrafı kaldır` |
| Fotoğraf: ekran okuyucu | `Fotoğraf hazırlanıyor`<br>`Fotoğraf gönderiliyor`<br>`Fotoğraf yükleniyor`<br>`{n}. arıza fotoğrafı`<br>`{n}. arıza fotoğrafı, büyük` |

## Kabul Kriterleri
- **AC-7.1** Operator kendi UID'siyle bildirim oluşturur. Test: `fault_test.dart`, `rules.test.mjs`
- **AC-7.3** Manager bütün bildirimleri görür ve değerlendirir; çözüm özet ister. Test: `fault_test.dart`, `rules.test.mjs`
- **AC-7.4** Manager arızayı kaynak göstererek iş emrine geçer. Test: `fault_test.dart`
- **AC-7.5** Çift dokunuş tek bildirim oluşturur. Test: `fault_test.dart`
- **AC-18.2** Fotoğraf isteğe bağlıdır; kamera/galeri hatası açıklanır. Test: `fault_photo_test.dart`
- **AC-18.4** Liste fotoğrafı okumadan sayısını gösterir. Test: `fault_photo_test.dart`
- **AC-18.8** Fotoğraf büyük açılır; form ve detay küçük telefona sığar. Test: `fault_photo_test.dart`

## Kapsam Dışı
Operator'ün açıklama düzenleme ekranı, yorumlaşma, video.

## Çıktılar
`lib/features/faults/presentation/`
