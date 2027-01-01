# 3 – Kimlik doğrulama ve oturum

Kayıt, oturum ve ilk Admin hesabı. Roller ve erişim: [Authorization.md](Authorization.md).

**Amaç:** Oturumu tek bir durum makinesiyle çözmek; eksik, devre dışı veya geçersiz profilin korumalı ekranı açmasını önlemek.

**Bağlam:** P-3.1 ve P-3.2 ([Auth/base.txt](../Modules/Auth/base.txt)) tamamlanmış olmalıdır.

## İlk Admin
Uygulamadan Admin oluşturulamaz. İlk Admin normal kayıt olur, sonra proje sahibi Firebase Console'da `users/{uid}` belgesindeki `roleId` alanını `admin` yapar (`docs/firebase-setup.md` §2). Yönetici hesabı paylaşılmaz.

## Promptlar

### P-3.3 – Oturum denetleyicisi
```text
lib/features/auth/providers/auth_providers.dart: authRepositoryProvider; sealed SessionState (Loading, SignedOut,
Ready(user), ProfileMissing(authUser), Blocked(mesaj), Error(mesaj)); sessionProvider ve SessionController.
- authStateChanges dinlenir; aynı UID iki kez çözülmez; _generation eski sonucu yok sayar; kayıt sürerken
  (_registering) profil yazılmadan oturum çözülmez.
- Profil yoksa ProfileMissing; rolü dört rolden biri değilse Blocked ("Hesabınızın profili geçersiz. Lütfen
  yöneticinize başvurun."); status active değilse Blocked ("Hesabınız devre dışı. Lütfen yöneticinize başvurun.");
  hata olursa Error.
- Uygulama açılışında (restored) cihazdaki profil geçerli ve aktifse Ready hemen açılır, sunucu aynı anda
  okunur: devre dışı/eksik/reddedilen oturumu kapatır, değişen rol uygulanır, ağ hatasında kopya kalır, aynı
  profil yeniden çizim yapmaz. Yeni girişte sunucu beklenir. Kopya yalnız arayüz hızıdır; Rules her işlemde
  sunucudaki rolü denetler.
- signIn, register, signOut, reload, updateProfile; sendPasswordReset "user-not-found" hatasını yutar (hesap
  varlığı sızmaz); createMissingProfile yalnız Operator profili yazar (ad yoksa e-postanın @ öncesi).
sessionScopeProvider: hazır oturumda 'uid|roleId', yoksa null. Kullanıcıya bağlı her önbellek bunu izler.
```

## Kabul Kriterleri
- **AC-3.3** Parola sıfırlama hesabın var olup olmadığını göstermez. Test: `session_test.dart`
- **AC-3.4** Eksik veya devre dışı profil korumalı ekrana ulaşmaz. Test: `widget_test.dart`

## Kapsam Dışı
Sosyal giriş, MFA, e-posta doğrulama zorunluluğu, istemciden Admin oluşturma.

## Çıktılar
`lib/features/auth/providers/auth_providers.dart`; İlk Admin adımları: `docs/firebase-setup.md` §2
