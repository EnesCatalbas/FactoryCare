# 8 – İş emri ekranları

Modül: [base.md](../Modules/WorkOrder/base.md), [authz.md](../Modules/WorkOrder/authz.md). Ekran numaraları: [Navigation.md](Navigation.md). Görsel kurallar: [Design.md](Design.md).

**Amaç:** İş emrini açmak, atamak, izlemek; teknisyenin işi başlatıp tamamlaması.

**Bağlam:** P-8.1–P-8.3, P-16 bileşenleri. Bakım kaydı kartı P-9, parça kartı P-10 ile tamamlanır.

## Ekranlar
| # / ekran | Amaç; rol |
|---|---|
| 16 Work Order List | İşleri yönet; Admin/Manager all, Tech assigned |
| 17 Work Order Detail | İşi yürüt; yönetici veya atanan teknisyen |

## Promptlar

### P-8.5 – İş emri listesi
```text
work_order_chips.dart: WorkOrderStatusChip (Açık kırmızı; Atandı, Devam ediyor turuncu; Tamamlandı yeşil; İptal edildi gri).
work_order_list_screen.dart (/work-orders?status=&priority=&machineId=): FilterMenu "Durum" (Tümü, Aktif (bitmemiş),
beş durum) ve "Öncelik"; makine etiketi. RecordCard: "{öncelik} öncelik", başlık, makine kodu, teknisyen, "Termin:
gg.aa.yyyy", dört aşamalı StageBar (iptalde yok), durum ve "Gecikmiş" rozeti. Teknisyen satırı: yöneticide ad,
"Atanmadı" veya "Teknisyen (artık aktif değil)"; teknisyende "Size atandı". Admin/Manager'da "İş emri oluştur".
Operator'e sorgusuz açıklama gösterilir.
```

### P-8.6 – İş emri oluşturma
```text
work_order_create_screen.dart (/work-orders/new?faultId=&machineId=): Makine *; "İş tanımı" (Başlık *, Açıklama,
Öncelik *); "Atama ve termin" (Teknisyen (isteğe bağlı), "Sonra ata"; Termin tarihi). faultId varsa başlık "Arıza:
{başlık}", açıklama, öncelik ve makine doldurulur, makine kilitlenir. Arıza aktif değilse uyarı. İptal edilmemiş iş emri
varsa listelenir, açma bağlantısı verilir ve "Yine de yeni iş emri aç" işaretlenmeden gönderilmez. Teknisyen listesi
alınamazsa atamasız oluşturulabilir. Çift gönderim engellenir; başarıda "İş emri oluşturuldu." ve detay.
Termin takvimi bugünden (yıl + 3)'ün 1 Ocak gününe kadar açıktır; pencere başlığı "Termin tarihi".
```

### P-8.7a – İş emri detayı: ortak görünüm
```text
work_order_detail_screen.dart (/work-orders/:id): başlık, durum ve öncelik rozetleri, StatusSteps (iptalde yok).
Bilgi kartı: makine, teknisyen, termin ("(gecikmiş)"), oluşturulma, başlangıç, tamamlanma, açıklama, tamamlama özeti.
Teknisyen satırı: atanan kişide "Siz", yöneticide ad veya "Teknisyen (artık aktif değil)", atama yoksa "Atanmadı".
Kaynak arızanın fotoğrafları (P-18.5 bölümü; faultPhotoCount > 0 ise), "Makine detayı"; yöneticide "Kaynak arıza".
Yazma sürerken düğmeler kilitli. Başkası değiştirdiyse mesaj gösterilir, güncel kayıt yüklenir; üzerine yazılmaz.
```

### P-8.7b – İş emri detayı: teknisyenin işlemleri
```text
work_order_detail_screen.dart, yalnız atanan teknisyene:
- assigned: altta sabit "İşi başlat". in_progress: altta sabit "Tamamla" ve sayfada "İşi tamamla" bölümü,
  "Tamamlama özeti *". Özet boşsa istek gönderilmez, hata alanın altında çıkar.
Atanan teknisyen ve yöneticiye:
- "Kullanılan parçalar" (in_progress veya completed): bu işin stok hareketleri; "Parça kullan" →
  /inventory/movements/new?workOrderId=&type=out.
- "Bakım kaydı" (yalnız completed): kayıt yoksa "Bakım kaydı oluştur" → /maintenance-plans/record/new?workOrderId=;
  varsa özeti ve "Bakım geçmişini aç" → /maintenance-plans/records?machineId=.
```

### P-8.7c – İş emri detayı: yöneticinin planlaması
```text
work_order_detail_screen.dart, yalnız Admin/Manager ve iş tamamlanmamış, iptal edilmemişken "Planlama":
- Teknisyen ata/değiştir (yalnız open/assigned), Öncelik, Termin tarihi (temizlenebilir; takvim sınırları P-8.6'daki gibi),
  "Kaydet".
  Yalnız değişen alanlar gönderilir; değişiklik yoksa "Değişiklik yapılmadı.".
- "İptal et" yalnız open/assigned'da ve onayla.
- Atanan teknisyen artık aktif değilse sayfanın üstünde uyarı. Teknisyen listesi alınamazsa uyarı ve "Tekrar dene".
```

## Bölüm sırası
Yukarıdan aşağıya. Koşulu sağlanmayan bölüm hiç gösterilmez.

**İş emri detayı:** geri bağlantısı "İş emri listesi" → başlık → durum ve öncelik rozetleri → aşamalar → işlem hatası → pasif teknisyen uyarısı → bilgi kartı → kaynak arızanın fotoğrafları → bağlantılar ("Makine detayı", "Kaynak arıza") → "Kullanılan parçalar" → "Bakım kaydı" → teknisyende "İşi tamamla" → yöneticide "Planlama" → teknisyende altta sabit "İşi başlat" veya "Tamamla".

**İş emri oluşturma:** geri bağlantısı "İş emri listesi" (arızadan gelince "Arıza detayı") → başlık "İş emri oluştur" → kaynak arıza hatası veya uyarısı → var olan iş emirleri ve onay kutusu → makine ve teknisyen listesi hataları → işlem hatası → Makine → İş tanımı → Atama ve termin → altta sabit "Oluştur".

## Ekran metinleri
Metinler aynen kullanılır; `{…}` yerine değer gelir. Burada olmayan ortak metinler: [Design.md](Design.md), "Ortak metinler".

| Ekran / durum | Metin |
|---|---|
| Liste: yükleniyor / filtrede boş | `İş emirleri yükleniyor...`<br>`Filtreye uygun iş emri bulunamadı.` |
| Liste: boş (yönetici / Technician) | `Henüz iş emri yok.`<br>`Size atanmış iş emri yok.` |
| Liste: Operator | `İş emri durumunu ilgili arıza kaydının detayından takip edebilirsiniz.` |
| Liste: makine etiketi; teknisyen adları henüz yok | `Seçili makinenin iş emirleri`<br>`Teknisyen atandı` |
| Oluşturma: kaynak arıza | `Kaynak arıza yüklenemedi. {hata}`<br>`Bu arıza artık aktif değil (çözülmüş, kapatılmış veya iptal). Yine de iş emri açabilirsiniz.` |
| Oluşturma: var olan iş emri | `Bu arıza için {n} iş emri zaten var: {başlıklar ve durumlar}.`<br>`Mevcut iş emrini aç: {başlık}` |
| Oluşturma: onay kutusu işaretlenmedi | `Bu arıza için açık iş emri var. Yine de yeni iş emri açmak için onay kutusunu işaretleyin.` |
| Oluşturma: teknisyen alanı | `Boş bırakılırsa iş emri "Açık" kalır.`<br>`Teknisyen listesi alınamadı; şimdilik atama yapmadan oluşturabilirsiniz. {hata}` |
| Detay: yükleniyor / yok | `İş emri yükleniyor...`<br>`İş emri bulunamadı veya erişilebilir değil.`<br>`İş emri listesine dön` |
| Detay: başarı | `İş başlatıldı.`<br>`İş emri tamamlandı.`<br>`İş emri güncellendi.`<br>`İş emri iptal edildi.` |
| Detay: iptal onayı | `İş emri iptal edilsin mi?`<br>`İş emri silinmez; "İptal edildi" olarak kalır ve geri alınamaz.` |
| Detay: teknisyen pasif / liste alınamadı | `Atanan teknisyen artık aktif değil. Başka bir teknisyen atayın veya iş emrini iptal edin.`<br>`Teknisyen listesi alınamadı. {hata}` |
| Planlama: teknisyen alanı | `Teknisyen ata`<br>`Teknisyeni değiştir`<br>`Değiştirme` |
| Parçalar | `Parça kullanımı alınamadı.`<br>`Bu iş emrinde henüz parça kullanımı kaydedilmedi.` |
| Bakım kaydı | `Bakım kaydı durumu alınamadı.`<br>`Bu iş için henüz bakım kaydı oluşturulmadı.`<br>`Bu iş için bakım kaydı oluşturuldu: {özet}` |

## Kabul Kriterleri
- **AC-8.1** Manager arızadan iş emri açar ve aktif teknisyen atar. Test: `work_order_test.dart`
- **AC-8.2** Atanan teknisyen işi başlatır ve özetle tamamlar. Test: `work_order_test.dart`, `rules.test.mjs`
- **AC-8.4** Operator bağlı işin yalnız özetini görür. Test: `work_order_test.dart`

## Kapsam Dışı
Takvim görünümü, sürükle bırak, teknisyenin planlama alanlarını değiştirmesi.

## Çıktılar
`lib/features/work_orders/presentation/`
