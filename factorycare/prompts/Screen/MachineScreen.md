# 6 – Makine ekranları

Modül: [base.txt](../Modules/Machine/base.txt), [authz.txt](../Modules/Machine/authz.txt). Ekran numaraları: [Navigation.md](Navigation.md). Görsel kurallar: [Design.md](Design.md).

**Amaç:** Makineleri bulmak, ayrıntısını görmek, eklemek, düzenlemek ve devre dışı bırakmak.

**Bağlam:** P-6.1–P-6.4, P-16 bileşenleri.

## Ekranlar
| # / ekran | Amaç; rol |
|---|---|
| 10 Machine List | Makine bul; tüm girişli, kapsam |
| 11 Machine Detail | Makine ve ilişkili işler; tüm uygun rol |
| 12 Machine Create/Edit | Varlık düzenle; Admin/Manager |

## Promptlar

### P-6.6 – Makine listesi
```text
machine_list_screen.dart (/machines): "Ara (kod veya ad başlangıcı)" kutusu (gecikmeli, temizleme düğmeli),
FilterMenu "Üretim hattı" ve "Durum". RecordCard: kod, sağ üstte MachineStatusChip, ad, konum "Fabrika › Hat",
kategori. Admin/Manager için "Makine ekle" düğmesi. Boş liste ile filtre sonucu boş ayrı mesajdır; filtrede
"Filtreleri temizle". Sonda "Daha fazla yükle"; truncated ise aramayı daraltma notu. Aşağı çekince yenilenir.
machine_status_chip.dart: Çalışıyor yeşil, Bakımda turuncu, Hizmet dışı kırmızı, Devre dışı gri.
```

### P-6.7 – Makine detayı
```text
machine_detail_screen.dart (/machines/:id): "Makine listesi" geri bağlantısı, RecordHeader, kod, durum rozeti, konum
kartı "Fabrika › Bölüm › Üretim hattı" (bölüm yalnız varsa), kategori, üretici, model, seri no, devreye alma
(gg.aa.yyyy), notlar; boş alan satırı gösterilmez. "Arıza bildir" (aktif makine, yetkili rol) →
/faults/new?machineId=. Admin/Manager: "Düzenle" ve onaylı "Devre dışı bırak" / "Yeniden etkinleştir".
"İlgili kayıtlar": role açık olan arıza, iş emri, bakım planı ve bakım geçmişi bağlantıları, machineId filtresiyle.
```

### P-6.8 – Makine formu ve tanım penceresi
```text
machine_form_screen.dart (/machines/new, /machines/:id/edit), ActionBarLayout ve "Kaydet". Bölümler:
Temel bilgiler: Makine adı *, Makine kodu * (yardım "Benzersiz olmalı (ör. PRS-01)").
Sınıflandırma: Üretim hattı * + "Yeni üretim hattı", Makine kategorisi * + "Yeni kategori", Durum *.
Ek bilgiler: Üretici, Model, Seri numarası, Devreye alma tarihi (temizlenebilir), Notlar.
Yalnız aktif tanımlar listelenir; kayıttaki devre dışı tanım "- devre dışı" ekiyle görünür. Sunucudan gelen alan
hatası alanın altında çıkar, alan değişince silinir. Başarıda "Makine kaydedildi." ve detay. Dosya/fotoğraf alanı yok.
reference_dialog.dart: showReferenceDialog(context, kind, {item}): "Yeni üretim hattı" / "Üretim hattı düzenle";
Ad *, Kod *; depoda Konum; hatta Fabrika * ve Bölüm, bölümde Fabrika (isteğe bağlı) ile içinden yeni fabrika/bölüm
ekleme. Kaydedince katalog yenilenir ve yeni kayıt seçili döner.
```

## Bölüm sırası
Yukarıdan aşağıya. Koşulu sağlanmayan bölüm hiç gösterilmez.

**Makine detayı:** geri bağlantısı "Makine listesi" → başlık → kod → durum rozeti → konum kartı → bilgi kartı (kategori, üretici, model, seri numarası, devreye alma, notlar) → "Arıza bildir" → "Düzenle" ve "Devre dışı bırak" / "Yeniden etkinleştir" → "İlgili kayıtlar" (arıza bildirimleri, iş emirleri, bakım planları, bakım geçmişi).

**Makine formu:** geri bağlantısı "Makine listesi" (düzenlemede "Makine detayı") → başlık → liste hatası → işlem hatası → Temel bilgiler → Sınıflandırma (her seçimin altında yeni tanım düğmesi) → Ek bilgiler → altta sabit "Kaydet".

## Ekran metinleri
Metinler aynen kullanılır; `{…}` yerine değer gelir. Burada olmayan ortak metinler: [Design.md](Design.md), "Ortak metinler".

| Ekran / durum | Metin |
|---|---|
| Liste: yükleniyor / boş / filtrede boş | `Makineler yükleniyor...`<br>`Henüz makine kaydı yok.`<br>`Filtreye uygun makine bulunamadı.` |
| Liste: arama | `Aramayı temizle`<br>`Sonuçlar sınırlandı. Tüm eşleşmeleri görmek için aramayı daraltın.` |
| Liste: tanımlar alınamadı | `Hat ve kategori adları alınamadı; filtre kullanılamıyor.` |
| Detay: yükleniyor / yok | `Makine yükleniyor...`<br>`Makine bulunamadı veya erişilebilir değil.`<br>`Makine listesine dön` |
| Detay: tanım adı yok / alınamadı | `Kayıt bulunamadı`<br>`Alınamadı`<br>`Fabrika, hat ve kategori adları alınamadı.` |
| Detay: devre dışı bırakma onayı | `Makine devre dışı bırakılsın mı?`<br>`"{ad}" devre dışı bırakılacak. Makine silinmez; arıza, iş emri ve bakım geçmişi korunur. Daha sonra yeniden etkinleştirebilirsiniz.` |
| Detay: etkinleştirme onayı | `Makine yeniden etkinleştirilsin mi?`<br>`"{ad}" yeniden "Çalışıyor" durumuna alınacak.`<br>`Etkinleştir` |
| Detay: başarı | `Makine devre dışı bırakıldı.`<br>`Makine yeniden etkinleştirildi.` |
| Detay: bağlantılar | `Arıza bildirimleri`<br>`İş emirleri`<br>`Bakım planları`<br>`Bakım geçmişi`<br>`Bu rol için ilgili kayıt bağlantısı yok.` |
| Form: başlıklar | `Yeni makine`<br>`Makineyi düzenle` |
| Form: kayıt yok / tanımlar alınamadı | `Düzenlenecek makine bulunamadı.`<br>`Hat ve kategori listesi alınamadı. {hata}` |
| Tanım penceresi: alanlar | `Konum (isteğe bağlı)`<br>`Fabrika (isteğe bağlı)`<br>`Bölüm (isteğe bağlı)`<br>`Yok`<br>`Yeni fabrika`<br>`Yeni bölüm` |
| Tanım penceresi: eksik alan | `Ad gerekli.`<br>`Kod gerekli.`<br>`Fabrika seçin.` |

## Kabul Kriterleri
- **AC-6.1** Geçerli makine kaydedilir ve detayı açılır. Test: `machine_test.dart`
- **AC-6.4** Makine silinmez, devre dışı bırakılır. Test: `machine_test.dart`, `rules.test.mjs`
- **AC-6.5** Detay geçmişe bağlanır; dosya veya görsel alanı yoktur. Test: `machine_test.dart`

## Kapsam Dışı
QR/barkod, harita, makine silme düğmesi.

## Çıktılar
`lib/features/machines/presentation/{machine_list_screen,machine_detail_screen,machine_form_screen,machine_status_chip,reference_dialog}.dart`
