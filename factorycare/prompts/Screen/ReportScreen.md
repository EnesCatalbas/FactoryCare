# 12 – Rapor ekranı

Modül: [base.md](../Modules/Report/base.md), [authz.md](../Modules/Report/authz.md). Ekran numaraları: [Navigation.md](Navigation.md). Görsel kurallar: [Design.md](Design.md).

**Amaç:** Dönem ve duruma göre sayıları ve kayıtları aynı ekranda göstermek.

**Bağlam:** P-12.1–P-12.2, P-9.5 `PagedFooter`.

## Ekranlar
| # / ekran | Amaç; rol |
|---|---|
| 22 Reporting | Operasyon özeti; Admin/Manager; Tech kendi iş özeti; Operator kendi arızaları |

## Promptlar

### P-12.4 – Raporlar
```text
reports_screen.dart (/reports?section=&status=&days=&from=&to=): kapsam cümlesi; birden çok bölüm varsa bölüm seçimi; tarihli
bölümde "7 gün", "30 gün", "90 gün", "Tarih seç"; dönem açıklaması ("Bildirim tarihi: son 30 gün").
"Tarih seç" takvimi 1 Ocak 2000'den bugünden iki yıl sonrasına kadar açıktır; planların tarihi ileride olabilir.
"Özet": "Toplam: n" ve durum başına "Etiket: n" seçenekleri; dokununca liste süzülür, sayılar yeniden sorgulanmaz. Sayı hatasında
"Sayıları tekrar yükle". "Kayıtlar": RecordCard listesi; kayıt kendi detayını açar (bakım kaydı iş emrini, yoksa makineyi), geri
gelince filtre korunur. Boş aralık hata değildir; durum seçiliyse "Tüm durumlar".
```

## Bölüm sırası
Yukarıdan aşağıya. Koşulu sağlanmayan bölüm hiç gösterilmez.

**Raporlar:** kapsam cümlesi → bölüm seçimi → dönem seçimi → dönem açıklaması → "Özet" → "Kayıtlar" → yenileme uyarısı → kayıt listesi.

## Ekran metinleri
Metinler aynen kullanılır; `{…}` yerine değer gelir. Burada olmayan ortak metinler: [Design.md](Design.md), "Ortak metinler".

| Ekran / durum | Metin |
|---|---|
| Kapsam (yönetim / Technician / Operator) | `Kapsam: tüm operasyon kayıtları`<br>`Kapsam: size atanan iş emirleri ve kendi bakım kayıtlarınız`<br>`Kapsam: kendi arıza bildirimleriniz` |
| Dönem alanının adı | `Bildirim tarihi`<br>`Oluşturma tarihi`<br>`Bakım tarihi`<br>`Sonraki bakım` |
| Dönem açıklaması | `{alan}: son {n} gün`<br>`{alan}: {n} gün içinde (gecikenler dahil)`<br>`{alan}: {başlangıç} – {bitiş}`<br>`Makinelerin güncel durumu (tarih filtresi yok)` |
| Yükleniyor / boş (tarihli / tarihsiz bölüm) | `Rapor yükleniyor...`<br>`Seçilen aralıkta kayıt bulunamadı.`<br>`Bu filtreye uygun kayıt yok.` |
| Sayılar alınamadı | `Sayılar alınamadı. {hata}` |
| Tarih penceresi | `Tarih aralığı seçin`<br>`Uygula`<br>`Başlangıç`<br>`Bitiş`<br>`Geçersiz aralık.`<br>`Geçersiz tarih.`<br>`Tarih aralık dışında.` |

## Kabul Kriterleri
- **AC-12.1** Dönem ve durum filtreleri çalışır; boş aralık hata değildir. Test: `reporting_test.dart`
- **AC-12.4** Her bölüm kendi koleksiyonunu okur, kayıt detayı açılır. Test: `reporting_test.dart`

## Kapsam Dışı
Grafik, yazdırma, dışa aktarma.

## Çıktılar
`lib/features/reporting/presentation/reports_screen.dart`
