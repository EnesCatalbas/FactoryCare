# 6 – Tanımlar ekranı

Modül: [base.txt](../Modules/Machine/base.txt), [authz.txt](../Modules/Machine/authz.txt). Ekran numaraları: [Navigation.md](Navigation.md). Görsel kurallar: [Design.md](Design.md).

**Amaç:** Fabrika, bölüm, hat, kategori ve depo tanımlarını tek yerden yönetmek (FR-MACHINE-002).

**Bağlam:** P-6.3 repository, P-6.5 Rules, P-6.8 `showReferenceDialog`. Depo silme, kullanım denetimi yedek parça ve stok hareketlerini okuduğundan P-10.4 kuralları yazılınca çalışır; o adıma kadar yetki hatası beklenir, kural gevşetilmez.

## Ekranlar
| # / ekran | Amaç; rol |
|---|---|
| 24 Definitions | Tanımları yönet; Admin/Manager, silme yalnız Admin |

## Promptlar

### P-6.9 – Tanımlar
```text
definitions_screen.dart (/definitions), yalnız Admin/Manager; diğerine AccessDeniedView. Üstte tür seçimi:
Fabrikalar, Bölümler, Üretim hatları, Kategoriler, Depolar. Kart: ad; "KOD • üst kayıtlar"; Aktif / Devre dışı
rozeti; işlem menüsü: Düzenle, Devre dışı bırak / Etkinleştir, ve yalnız Admin'de, yalnız devre dışı kayıtta "Sil".
Devre dışı bırakma, etkinleştirme ve silme ayrı metinli onay ister; silme onayı geri alınamayacağını söyler.
Kullanılan kayıt silinmez, kullanan tür mesajda yazılır. Admin'e "Yalnızca devre dışı ve hiç kullanılmayan kayıtlar
silinebilir." notu. Sağ altta "Yeni {tür}". İşlem sürerken menüler kilitli. Sonra liste ve katalog yenilenir.
```

## Ekran metinleri
Metinler aynen kullanılır; `{…}` yerine değer gelir. Burada olmayan ortak metinler: [Design.md](Design.md), "Ortak metinler".

| Ekran / durum | Metin |
|---|---|
| Boş tür | `Bu türde henüz kayıt yok.` |
| Ekleme / düzenleme başarılı | `{tür} eklendi.`<br>`Değişiklikler kaydedildi.` |
| Devre dışı bırakma onayı | `Kayıt devre dışı bırakılsın mı?`<br>`"{ad}" yeni kayıtlarda seçilemez. Onu kullanan mevcut kayıtlar değişmez.` |
| Devre dışı bırakma başarılı | `Kayıt devre dışı bırakıldı.` |
| Etkinleştirme onayı | `Kayıt etkinleştirilsin mi?`<br>`"{ad}" yeniden seçilebilir olacak.` |
| Etkinleştirme başarılı | `Kayıt etkinleştirildi.` |
| Silme onayı | `Kayıt kalıcı olarak silinsin mi?`<br>`"{ad}" silinecek. Bu işlem geri alınamaz. Kullanılan kayıtlar silinmez.` |
| Silme başarılı | `Kayıt silindi.` |
| Silme engellendi (P-6.3) | `Bu kayıt kullanıldığı için silinemez. Kullanan kayıt türü: {türler}.`<br>`Silmek için önce kaydı devre dışı bırakın.` |
| İşlem menüsünün ipucu | `{ad} işlemleri` |

## Kabul Kriterleri
- **AC-6.6** Admin ve Manager tanımları ekler, düzenler ve devre dışı bırakır. Kullanılan tanım nedeniyle birlikte korunur; kullanılmayan onayla silinir; Manager silemez. Test: `definitions_test.dart`, `app_flow_test.dart`

## Kapsam Dışı
Toplu silme, kullanılan kaydı başka kayda taşıma.

## Çıktılar
`lib/features/machines/presentation/definitions_screen.dart`
