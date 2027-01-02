# 3 – Kimlik ve profil modülü

Yetkiler: authz.md. Ekranlar: AuthScreen.md, ProfileScreen.md.

**Amaç:** E-posta ve parolayla kayıt, giriş, çıkış ve parola sıfırlama için modeli, doğrulamayı ve repository'yi yazmak.
Açık kayıt her zaman Operator oluşturur.

**Bağlam:** P-1.2 hata türleri, P-2 Firebase ve Rules temeli.

## Promptlar

### P-3.1 – Kullanıcı modeli ve doğrulama
```text
lib/features/auth/models/app_user.dart: AuthUser(uid, email, displayName) ve AppUser. tryParse zorunlu
displayName, email, roleId, status String değilse null döner. isActive, isStaff, hasValidRole, roleLabel (Yönetici,
Bakım Yöneticisi, Teknisyen, Operatör, "Bilinmeyen rol"), sameAs (updatedAt hariç), copyWithProfile.
lib/features/auth/validators.dart: AuthValidators; hata yoksa null. Ad 1–80, e-posta biçimi, parola en az 8,
girişte yalnız boş olmama, parola tekrarı, telefon ≤20 (rakam + - boşluk parantez), ünvan ≤60. Mesajlar:
"Ad soyad boş bırakılamaz.", "Geçerli bir e-posta adresi girin.", "Parola en az 8 karakter olmalı.",
"Parolalar eşleşmiyor.", "Geçerli bir telefon numarası girin."; uzunluk hatalarında alan adı ve sınır yazılır.
```

### P-3.2 – Auth hataları ve repository
```text
lib/features/auth/data/auth_exception.dart: AuthException(code, message) AppException'dan türer, kind koddan
bulunur. mapFirebaseError Firebase Auth kodlarını Türkçeye çevirir, Auth dışı hatayı mapFirestoreError'a bırakır:
- user-not-found, wrong-password, invalid-credential: "E-posta veya parola hatalı." (üçünde de aynı)
- email-already-in-use: "Bu e-posta adresiyle zaten bir hesap var. Giriş yapmayı deneyin."
- weak-password: "Parola çok zayıf. Daha güçlü bir parola seçin."
- user-disabled: "Bu hesap devre dışı bırakılmış. Yöneticinize başvurun."
- too-many-requests: "Çok fazla deneme yapıldı. Lütfen bir süre sonra tekrar deneyin."
- network-request-failed: "İnternet bağlantısı kurulamadı. Bağlantınızı kontrol edip tekrar deneyin."
- operation-not-allowed: "E-posta ile giriş şu anda etkin değil."; diğerleri: "İşlem tamamlanamadı. Lütfen tekrar deneyin."
lib/features/auth/data/auth_repository.dart: AuthRepository arayüzü ve FirebaseAuthRepository.
- E-posta kırpılır ve küçük harfe çevrilir.
- register: Auth hesabı → görünen ad → users/{uid} {displayName, email, roleId: operator, status: active,
  createdAt, updatedAt}. Profil yazılamazsa çıkış yapar ve profile-incomplete hatası verir.
- loadProfile varsayılan kaynakla (önce sunucu), loadLocalProfile Source.cache ile okur.
- updateProfile yalnız displayName, phone, jobTitle, updatedAt yazar; boş isteğe bağlı alan silinir.
```

## Kabul Kriterleri
- **AC-3.1** Giriş, çıkış ve hatalı bilgi belgelendiği gibi çalışır. Test: widget_test.dart
- **AC-3.2** Kayıtta rol seçimi yoktur ve her zaman Operator oluşur. Test: widget_test.dart, session_test.dart

## Kapsam Dışı
Sosyal giriş, MFA, hesap silme, profil fotoğrafı, istemciden rol seçimi.

## Çıktılar
lib/features/auth/models/app_user.dart, lib/features/auth/validators.dart, lib/features/auth/data/
