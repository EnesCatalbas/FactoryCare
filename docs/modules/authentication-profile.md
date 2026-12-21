# Kimlik ve profil modülü

## Amaç ve kapsam
Public e-posta/şifre kaydı, giriş/çıkış, parola sıfırlama ve kullanıcının izinli profil alanlarını düzenlemesi. Kimlik Firebase Authentication’da, rol/organizasyon profili `users` içinde. Kayıt her zaman Operator olur. Provider, profile init ve route guard kapsamda; sosyal giriş, MFA ve admin self-service yok.

## Koleksiyonlar / ekranlar
`users`, `roles`; ekran 1 Splash, 2 Login, 3 Register, 4 Forgot Password, 6 User Profile, 23 Settings.

## Yetkiler ve akış
Her ziyaretçi register/login/reset yapabilir. Yeni Auth UID yalnız `roleId=operator`, `status=active` ile kendi kullanıcı belgesini oluşturur. Kullanıcı yalnız adı/telefon/iş ünvanı gibi izinli profil alanlarını günceller; rol, durum ve organizasyon alanını değiştiremez. Admin kullanıcıyı yönetir (detay `06`). Başarılı Auth sonrası users profili yüklenir; profil eksik veya disabled ise korumalı ana route açılmaz. Çıkış session ve router’ı auth ekranına alır.

## İş kuralları / doğrulama
E-posta formatı, parola minimumu, parola eşleşmesi ve ad boş olmama kontrol edilir; tekrar e-posta ve zayıf parola Firebase hata kodları Türkçeleştirilir. Role güvenli değerleri istemci seçiminden alınmaz. Reset yanıtı hesap varlığını ifşa etmeyen genel mesaj verir.

## Hatalar
İnternet kesintisi, Auth limit/credential hatası, Auth hesabı var ama profil yok, disabled profil ve Firestore permission-denied. Başarısız kayıt kısmi Auth hesabı bırakırsa kullanıcıya yeniden giriş/yardım akışı sunulur; privileged fallback yapılmaz.

## Kabul ve test
FR-AUTH-001/002 karşılanır; kayıt Operator profiliyle, giriş korumalı dashboard’a, logout Login’e gider. TEST-AUTH-01/02 ve TEST-SEC-01/02; kendi role update ve başka kullanıcı write reddedilir. İlgili modül promptu P03.

## Bağımlılıklar
P02 Firebase bağlantısı ve P04 ortak hata/Riverpod/GoRouter yapısı; kullanıcı yönetimi P11 bu profil modeline bağlıdır.
