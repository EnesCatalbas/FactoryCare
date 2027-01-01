# 5 – Pano ekranı

Modül: [base.txt](../Modules/Dashboard/base.txt), [authz.txt](../Modules/Dashboard/authz.txt). Ekran numaraları: [Navigation.md](Navigation.md). Görsel kurallar: [Design.md](Design.md).

**Amaç:** Kullanıcının işine uygun göstergeleri ve ana eylemini tek ekranda sunmak.

**Bağlam:** P-5.1 ve P-5.2.

## Ekranlar
| # / ekran | Amaç; rol |
|---|---|
| 5 Dashboard | Operasyon özeti; girişli, role filtreli |

## Promptlar

### P-5.4 – Pano
```text
lib/features/dashboard/presentation/dashboard_screen.dart, sırayla: "Hoş geldiniz, {ad}"; "{rol} • {kapsam}";
"Son güncelleme: SS:dd (yenilemek için aşağı çekin)"; herhangi bir kart hatalıysa uyarı bandı; hepsi sıfırsa boş notu;
ana eylem düğmesi (teknisyende "İşlerimi aç" → /work-orders?status=active, diğerlerinde turuncu "Arıza bildir" →
/faults/new); "Öncelikli" başlığı altında yan yana eşit iki kart; "Genel durum" altında kalan kartlar (2 sütun, 720 ve
üstünde 4). Aşağı çekince bütün sayımlar yenilenir; panoya dönmek yeniden sorgulamaz.
metric_card.dart: MetricCard: tür simgesi, etiket, sayı; sıfırda "Kayıt yok"; yüklenirken küçük gösterge; hatada
"Alınamadı" ve "Tekrar dene"; yetki reddinde "Erişim yok", yeniden deneme yok. Öncelikli ve sıfırdan büyük kart
kritik arızada kırmızı, diğerlerinde turuncu vurgulanır. Dokununca göstergenin rotası açılır.
```

## Ekran metinleri
Metinler aynen kullanılır; `{…}` yerine değer gelir. Burada olmayan ortak metinler: [Design.md](Design.md), "Ortak metinler".

| Ekran / durum | Metin |
|---|---|
| En az bir kart hatalı | `Bazı bilgiler alınamadı. İlgili kartlardan tekrar deneyebilirsiniz.` |
| Bütün sayılar sıfır | `Henüz gösterilecek operasyon kaydı yok. Kayıtlar eklendikçe burada görünecek.` |

## Kabul Kriterleri
- **AC-5.1** Admin ve Manager altı göstergenin tümünü görür. Test: `dashboard_test.dart`
- **AC-5.4** Kart ilgili listeyi veya filtreyi açar. Test: `dashboard_test.dart`

## Kapsam Dışı
Grafik, kullanıcıya göre düzenlenen pano, son kayıt akışı.

## Çıktılar
`lib/features/dashboard/presentation/{dashboard_screen,metric_card}.dart`
