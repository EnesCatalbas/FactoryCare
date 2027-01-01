# 3 – Profil ve ayarlar ekranları

Modül: [base.txt](../Modules/Auth/base.txt), [authz.txt](../Modules/Auth/authz.txt). Ekran numaraları: [Navigation.md](Navigation.md). Görsel kurallar: [Design.md](Design.md).

**Amaç:** Kullanıcının izinli profil alanlarını düzenlemesi, hesap bilgisini görmesi ve çıkış yapması.

**Bağlam:** P-3.3 oturum denetleyicisi.

## Ekranlar
| # / ekran | Amaç; rol |
|---|---|
| 6 User Profile | Kendi profil; girişli |
| 23 Settings | Profil ve app tercihleri; girişli |

## Promptlar

### P-3.6 – Profil ve ayarlar
```text
profile_screen.dart (/profile, kabuk dışında, geri düğmesi /dashboard): düzenlenebilir "Ad soyad",
"Telefon (isteğe bağlı)", "Ünvan (isteğe bağlı)"; salt okunur E-posta, Rol, Durum (Aktif / Devre dışı) satırları;
"Kaydet" ve "Çıkış yap". Başarıda "Profiliniz güncellendi.", hatada ErrorBanner. Rol alanı yoktur.
settings_screen.dart (/settings): hesap satırı (ad, e-posta, rol) → /profile; "FactoryCare" satırı "Fabrika
bakım ve arıza yönetimi • Sürüm 1.0.0"; "Çıkış yap".
```

## Ekran metinleri
Metinler aynen kullanılır; `{…}` yerine değer gelir. Burada olmayan ortak metinler: [Design.md](Design.md), "Ortak metinler".

| Ekran / durum | Metin |
|---|---|
| Profil: üst çubuk ve başarı | `Profilim`<br>`Profiliniz güncellendi.` |
| Ayarlar: üst çubuk | `Ayarlar` |

## Kabul Kriterleri
AC-3.5 ekran tarafında `widget_test.dart` ile doğrulanır: rol, durum ve e-posta salt okunurdur.

## Kapsam Dışı
Tema/dil seçimi, bildirim ayarları, e-posta veya parola değiştirme.

## Çıktılar
`lib/features/auth/presentation/{profile_screen,settings_screen}.dart`
