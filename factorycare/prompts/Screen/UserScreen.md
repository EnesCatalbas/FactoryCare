# 11 – Kullanıcı ve rol ekranları

Modül: [base.txt](../Modules/User/base.txt), [authz.txt](../Modules/User/authz.txt). Ekran numaraları: [Navigation.md](Navigation.md). Görsel kurallar: [Design.md](Design.md).

**Amaç:** Admin'in kullanıcıları bulması, rol ve durumunu yönetmesi, rol tanımlarını görmesi.

**Bağlam:** P-11.1–P-11.2, P-16 bileşenleri. Dört ekran da Admin değilse sorgu yapmadan AccessDeniedView gösterir.

## Ekranlar
| # / ekran | Amaç; rol |
|---|---|
| 7 User Management | Kullanıcı yönet; Admin; Manager sadece atama için sınırlı seçim |
| 8 User Detail/Edit | Profil/rol/deaktivasyon; Admin |
| 9 Role & Permission | Dört rol kataloğu; Admin |

## Promptlar

### P-11.4 – Kullanıcı listesi ve detayı
```text
users_screen.dart (/users?roleId=&status=): "Ada göre ara (yüklenen kayıtlar)", FilterMenu "Rol" ve "Durum" (Aktif, Pasif); kartta
InitialsAvatar, ad, rol, görev ve durum rozeti; e-posta ve telefon yalnız detayda.
user_detail_screen.dart (/users/:uid): ad, rol, durum, kendisiyse "Siz" rozeti; E-posta, Telefon, Görev, Fabrika, Bölüm;
"Düzenle". Kendi hesabında rol/durum değiştirilemeyeceği notu.
```

### P-11.5 – Kullanıcı düzenleme
```text
user_edit_screen.dart (/users/:uid/edit): "Kişisel bilgiler" (Ad soyad *, Görev, Telefon), "Organizasyon" (Fabrika,
Bölüm), "Yetki"
(Rol *, "Hesap aktif" anahtarı; kendi hesabında kilitli). Rol değişikliği ve pasifleştirme onay ister. Başkası değiştirdiyse hata
ve "Güncel bilgileri yükle". Kaydedince listeler ve aktif teknisyenler yenilenir, "Kullanıcı güncellendi.".
```

### P-11.6 – Roller ve izinler
```text
roles_screen.dart (/roles): bilgilendirme metni (roller sabittir, erişimi Rules belirler); eksik tanım varsa uyarı ve
"Eksik tanımları
oluştur"; dört rol kartı ("Sistem rolü", açıklama, izin sayısı, "Açıklamayı düzenle"); kaynağa göre gruplu "İzin kataloğu"
(ad, kaynak.eylem, açıklama, düzenleme). Rol ekleme ve silme yoktur.
```

## Bölüm sırası
Yukarıdan aşağıya. Koşulu sağlanmayan bölüm hiç gösterilmez.

**Kullanıcı detayı:** geri bağlantısı "Kullanıcı listesi" → ad, rol ve durum → "Siz" rozeti → bilgi kartı (e-posta, telefon, görev, fabrika, bölüm) → kendi hesabı notu → "Düzenle".

**Kullanıcı düzenleme:** geri bağlantısı "Kullanıcı detayı" → başlık "Kullanıcıyı düzenle" → işlem hatası ve "Güncel bilgileri yükle" → Kişisel bilgiler → Organizasyon → Yetki → altta sabit "Kaydet".

**Roller ve izinler:** başlık → bilgilendirme → işlem hatası → eksik tanım uyarısı ve düğmesi → dört rol kartı → "İzin kataloğu" (kaynağa göre gruplu).

## Ekran metinleri
Metinler aynen kullanılır; `{…}` yerine değer gelir. Burada olmayan ortak metinler: [Design.md](Design.md), "Ortak metinler".

| Ekran / durum | Metin |
|---|---|
| Liste: yükleniyor / boş | `Kullanıcılar yükleniyor...`<br>`Henüz kullanıcı yok.` |
| Liste: filtrede / aramada boş | `Filtreye uygun kullanıcı bulunamadı.`<br>`Aramaya uygun kullanıcı bulunamadı.` |
| Detay ve düzenleme: yükleniyor / yok | `Kullanıcı yükleniyor...`<br>`Kullanıcı bulunamadı.`<br>`Kullanıcı listesine dön` |
| Detay: kendi hesabı | `Kendi rolünüzü veya durumunuzu değiştiremezsiniz; yalnız profil bilgileriniz düzenlenebilir.` |
| Düzenleme: rol onayı | `Rol değişikliği`<br>`{ad}: {eski rol} → {yeni rol}. Kullanıcının erişimi hemen değişir.`<br>`Rolü değiştir` |
| Düzenleme: pasifleştirme onayı | `Kullanıcı pasifleştirilsin mi?`<br>`{ad} artık uygulamayı kullanamaz ve yeni iş atanamaz. Geçmiş kayıtlar korunur.`<br>`Pasifleştir` |
| Düzenleme: yardım | `Pasif kullanıcı uygulamayı kullanamaz ve iş atanamaz.`<br>`Kendi rolünüzü değiştiremezsiniz.`<br>`Kendi hesabınızı pasifleştiremezsiniz.` |
| Roller: yükleniyor | `Roller yükleniyor...` |
| Roller: bilgilendirme | `Sistemde tam olarak dört sabit rol vardır; rol eklenemez veya silinemez. Bu tanımlar bilgi amaçlıdır: erişimi kullanıcının rolü ve Firestore Rules belirler.` |
| Roller: eksik tanım | `Eksik rol tanımı: {roller}. Eksik tanım hiçbir kullanıcıya ek yetki vermez.`<br>`{n} izin tanımı eksik.`<br>`Tanım henüz oluşturulmadı.` |
| Roller: oluşturma sonucu | `{n} tanım oluşturuldu.`<br>`Eksik tanım yok.` |
| Roller: izinler | `{n} izin tanımlı`<br>`İzin kataloğu alınamadı.`<br>`İzin tanımı yok.` |
| Roller: kaynak grupları | `Makineler`<br>`Arızalar`<br>`İş emirleri`<br>`Bakım`<br>`Stok`<br>`Kullanıcılar`<br>`Roller`<br>`Raporlar` |

## Kabul Kriterleri
- **AC-11.1** Admin rol atar ve kullanıcıyı pasifleştirir. Test: `users_test.dart`

## Kapsam Dışı
Toplu işlem, kullanıcı daveti, izinleri kullanıcı başına açma.

## Çıktılar
`lib/features/users/presentation/`
