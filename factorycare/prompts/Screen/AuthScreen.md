# 3 – Giriş ve kayıt ekranları

Modül: [base.txt](../Modules/Auth/base.txt), [authz.txt](../Modules/Auth/authz.txt). Ekran numaraları: [Navigation.md](Navigation.md). Görsel kurallar: [Design.md](Design.md).

**Amaç:** Oturumu çözen açılış ekranı ile giriş, kayıt ve parola sıfırlama formları.

**Bağlam:** P-3.1–P-3.3, P-16 tema ve amblem.

## Ekranlar
| # / ekran | Amaç; rol |
|---|---|
| 1 Splash | Oturum açılışını çöz; herkes |
| 2 Login | Oturum; herkes |
| 3 Register | Operator kayıt; herkes |
| 4 Forgot Password | Sıfırlama; herkes |

## Promptlar

### P-3.5 – Açılış, giriş, kayıt, parola sıfırlama
```text
lib/features/auth/presentation/auth_widgets.dart: AuthScaffold(title, children): ortalı, kaydırılabilir, en çok
420 genişlik; 72'lik BrandEmblem, "FactoryCare", sayfa başlığı, sonra alanlar.
splash_screen.dart: SessionLoading → gösterge ve "Oturum kontrol ediliyor..."; SessionError → "Oturum açılamadı",
"Tekrar dene", "Çıkış yap"; ProfileMissing → "Profiliniz bulunamadı", "Profili oluştur", "Çıkış yap";
Blocked → "Erişim kapalı", yalnız "Çıkış yap".
login_screen.dart: E-posta, Parola (gizli), "Giriş yap", "Parolamı unuttum", "Hesabınız yok mu? Kayıt olun".
register_screen.dart: Ad soyad, E-posta, Parola (yardım: "En az 8 karakter"), Parola (tekrar), "Kayıt ol",
"Zaten hesabınız var mı? Giriş yapın". Rol alanı yoktur.
forgot_password_screen.dart: E-posta, "Bağlantı gönder", "Girişe dön"; bilinen ve bilinmeyen e-postada aynı
genel başarı mesajı.
Ortak: P-3.1 doğrulayıcıları, ErrorBanner, BusyButton; işlem sürerken düğmeler kilitli; son alanda klavyenin
bitir tuşu gönderir; yönlendirmeyi router yapar.
```

## Ekran metinleri
Metinler aynen kullanılır; `{…}` yerine değer gelir. Burada olmayan ortak metinler: [Design.md](Design.md), "Ortak metinler".

| Ekran / durum | Metin |
|---|---|
| Parola sıfırlama: gönderildi | `Bu e-posta adresi kayıtlıysa parola sıfırlama bağlantısı gönderildi. Gelen kutunuzu ve istenmeyen klasörünü kontrol edin.` |
| Açılış: profil yok | `Hesabınız var ancak kullanıcı profiliniz oluşturulmamış. Operatör profilinizi şimdi oluşturabilir veya çıkış yapabilirsiniz.` |

## Kabul Kriterleri
AC-3.1, AC-3.2, AC-3.3 ve AC-3.4 bu ekranlarda doğrulanır (`widget_test.dart`, `session_test.dart`).

## Kapsam Dışı
Sosyal giriş düğmeleri, "beni hatırla", tanıtım sayfaları.

## Çıktılar
`lib/features/auth/presentation/{auth_widgets,splash_screen,login_screen,register_screen,forgot_password_screen}.dart`
