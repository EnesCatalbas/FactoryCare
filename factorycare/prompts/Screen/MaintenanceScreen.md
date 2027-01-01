# 9 – Bakım ekranları

Modül: [base.txt](../Modules/Maintenance/base.txt), [authz.txt](../Modules/Maintenance/authz.txt). Ekran numaraları: [Navigation.md](Navigation.md). Görsel kurallar: [Design.md](Design.md).

**Amaç:** Bakım planlarını izlemek ve yapılan bakımı geçmişe yazmak.

**Bağlam:** P-9.1–P-9.3, P-16 bileşenleri, P-7.3 `faultMachineOptions`.

## Ekranlar
| # / ekran | Amaç; rol |
|---|---|
| 18 Maintenance Plan | Planlı bakımı yönet; Admin/Manager, Tech read |
| 19 Maintenance Record | Tamamlanmayı kaydet; Manager/assigned Tech |

## Promptlar

### P-9.5 – Plan listesi ve detayı
```text
maintenance_widgets.dart: PlanStatusChip (Aktif yeşil, Duraklatıldı turuncu, Emekli gri), formatDay "gg.aa.yyyy", formatStamp,
PagedFooter, machineLabel, NotAvailableView ("Bu bölüm rolünüz için kullanılamıyor.").
plan_list_screen.dart (/maintenance-plans?status=&due=true&machineId=): FilterMenu "Durum" (Tümü, Vadesi gelen, üç durum),
"Bakım geçmişi" bağlantısı, makine etiketi. RecordCard: "Her {n} günde", ad, makine, "Sonraki: gg.aa.yyyy", durum ve "Vadesi
geldi" rozeti. Admin/Manager'da "Plan oluştur".
plan_detail_screen.dart (/maintenance-plans/:id): makine, aralık, sonraki bakım, son tamamlanma ("Henüz yok"), açıklama, görevler,
"Makine detayı". Admin/Manager ve emekli olmayan planda: "Bakımı kaydet" (aktif), "Düzenle", "Duraklat", "Yeniden etkinleştir",
onaylı "Emekliye ayır". Admin/Manager "Son bakım kayıtları" (5) ve "Tüm geçmişi gör" bağlantısını görür.
```

### P-9.6 – Plan formu
```text
plan_form_screen.dart (/maintenance-plans/new?machineId=, /:id/edit): Makine * (düzenlemede salt okunur), Plan adı *; "Zamanlama":
Aralık (gün) *, Sonraki bakım tarihi *; "Yapılacaklar": Görev listesi (her satıra bir görev), Açıklama. "Kaydet"; başarıda "Bakım
planı kaydedildi." ve detay. Emekli plan düzenlenemez.
```

### P-9.7a – Bakım kaydı formu
```text
record_form_screen.dart (/maintenance-plans/record/new?workOrderId=&planId=&machineId=):
- İş emrinden veya plandan gelince makine kilitli; yoksa aktif makinelerden seçilir.
- İş emrinde özet tamamlama özetinden, süre başlangıç–bitiş farkından (dakika) bir kez doldurulur.
- Alanlar: Makine *, Bakım özeti *, Süre (dakika). Kayıt zamanı seçilmez, kaydedildiği andır.
- Tamamlanmamış iş veya var olan kayıt kaydetmeyi engeller, nedeni yazar.
- İş emrindeki parça çıkışları listelenir ve usedPartIds olarak yazılır; alınamazsa kayıt yine oluşturulabilir.
- "Kaydı oluştur"; başarıda iş emrine, plana veya geçmişe döner.
```

### P-9.7b – Bakım geçmişi
```text
record_list_screen.dart (/maintenance-plans/records?machineId=&planId=): TimelineEntry listesi. Kartta sırayla: tür
simgesi ve adı, makine, "{tarih saat} • {süre} dk", özet, "İş emri" ve (Admin/Manager'da) "Plan" bağlantısı.
Üstte "Bakım planları" bağlantısı ve kaldırılabilir filtre etiketleri. Düzenleme ve silme düğmesi yoktur.
```

## Bölüm sırası
Yukarıdan aşağıya. Koşulu sağlanmayan bölüm hiç gösterilmez.

**Plan detayı:** geri bağlantısı "Plan listesi" → başlık → durum ve "Vadesi geldi" rozetleri → işlem hatası → bilgi kartı (makine, aralık, sonraki bakım, son tamamlanma, açıklama, görevler) → "Makine detayı" → yönetici düğmeleri (Bakımı kaydet, Düzenle, Duraklat veya Yeniden etkinleştir, Emekliye ayır) → yöneticide "Son bakım kayıtları" ve "Tüm geçmişi gör".

**Plan formu:** geri bağlantısı "Plan listesi" (düzenlemede "Plan detayı") → başlık → makine listesi hatası → işlem hatası → Makine → Plan adı → Zamanlama → Yapılacaklar → altta sabit "Kaydet".

**Bakım kaydı formu:** geri bağlantısı "Geri" → başlık "Bakım kaydı" → iş emri hatası → engel uyarısı → işlem hatası → Makine → iş emri başlığı → Bakım özeti → Süre → kayıt zamanı notu → kullanılan parçalar → "Yedek parça ve stok" bağlantısı → altta sabit "Kaydı oluştur".

## Ekran metinleri
Metinler aynen kullanılır; `{…}` yerine değer gelir. Burada olmayan ortak metinler: [Design.md](Design.md), "Ortak metinler".

| Ekran / durum | Metin |
|---|---|
| Plan listesi: yükleniyor / boş / filtrede boş | `Bakım planları yükleniyor...`<br>`Henüz bakım planı yok.`<br>`Filtreye uygun bakım planı bulunamadı.` |
| Plan listesi: makine etiketi | `Seçili makinenin planları` |
| Plan detayı ve formu: yükleniyor / yok | `Plan yükleniyor...`<br>`Plan bulunamadı.`<br>`Plan listesine dön` |
| Plan detayı: emekliye ayırma onayı | `Plan emekliye ayrılsın mı?`<br>`Plan silinmez; bakım geçmişi korunur ancak plan artık düzenlenemez ve yeniden etkinleştirilemez.` |
| Plan detayı: başarı | `Plan durumu güncellendi.` |
| Plan detayı: son kayıtlar | `Bakım geçmişi alınamadı.`<br>`Bu plan için henüz bakım kaydı yok.` |
| Plan formu: başlıklar | `Yeni bakım planı`<br>`Planı düzenle` |
| Plan formu: emekli plan | `Emekli plan düzenlenemez.`<br>`Plana dön` |
| Plan formu: yardım / eksik tarih | `Bakım tamamlandığında sonraki tarih bu kadar gün sonrasına ilerler.`<br>`Sonraki bakım tarihi gerekli.` |
| Bakım kaydı: engel | `Bakım kaydı yalnız tamamlanmış iş emri için oluşturulabilir (şimdiki durum: "{durum}").`<br>`Bu iş emri için bakım kaydı zaten oluşturulmuş.` |
| Bakım kaydı: iş emri | `İş emri: {başlık}`<br>`İş emri yüklenemedi. {hata}` |
| Bakım kaydı: not ve başarı | `Kayıt zamanı kaydedildiği an olarak alınır.`<br>`Bakım kaydı oluşturuldu.` |
| Bakım kaydı: parçalar | `Kullanılan parçalar`<br>`Bu iş emrinde kayıtlı parça kullanımı yok.`<br>`Kullanılan parçalar alınamadı; kayıt parça bağlantısı olmadan oluşturulur.` |
| Geçmiş: yükleniyor / boş / filtrede boş | `Bakım geçmişi yükleniyor...`<br>`Henüz bakım kaydı yok.`<br>`Filtreye uygun bakım kaydı bulunamadı.` |
| Geçmiş: filtre etiketleri | `Seçili makine`<br>`Seçili plan` |

## Kabul Kriterleri
- **AC-9.1** Plan oluşturulur, duraklatılır, emekliye ayrılır; geçmiş kalır. Test: `maintenance_test.dart`
- **AC-9.5** Geçmiş düzenlenemez, silinemez. Test: `maintenance_test.dart`

## Kapsam Dışı
Takvim görünümü, bildirim, belge eki.

## Çıktılar
`lib/features/maintenance/presentation/`
