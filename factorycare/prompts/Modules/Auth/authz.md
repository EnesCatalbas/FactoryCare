# 3 – Kimlik ve profil modülü: yetkiler

Erişimin tek kaynağı Authorization.md dosyasıdır; burada modüle özgü kısım yer alır. Modül tanımı: base.md.

**Amaç:** users belgesini kayıt ve kendi profilini düzenleme için güvenli kurallarla açmak.

**Bağlam:** P-2.2 yardımcıları. Admin'in kullanıcı yönetimi P-11.3'tedir.

## Promptlar

### P-3.4 – users Rules (kayıt ve kendi profili)
```text
firestore.rules /users/{userId}:
- create: kendi UID'si; alanlar displayName, email, roleId, status, createdAt, updatedAt (isteğe bağlı phone,
  jobTitle; departmentId ve factoryId null); email küçük harfle token e-postasına eşit; roleId 'operator';
  status 'active'; zaman damgaları request.time.
- get: kişinin kendisi (profil pasif olsa da), Admin, ya da aktif teknisyen belgesi için Manager.
- list: Admin hepsi; Manager yalnız rolü technician ve durumu active olan belgeler (P-8.2 teknisyen listesi ve
  P-6.3 tanım silme denetimi bu izne dayanır). Diğerlerine kapalı.
- update (kendisi, aktifken): yalnız displayName, phone, jobTitle, updatedAt değişir; ad boş olamaz.
- delete yok.
rules.test.mjs: ayrıcalıklı rol, yabancı UID, ek alan, yanlış e-posta, aktif olmayan kayıt ve kendi rol/durum/
bölüm/fabrika değişikliği, Manager'ın filtresiz kullanıcı listesi reddedilir; uygulamanın yazdığı kayıt ve alan temizleme biçimleri geçer.
```

## Kabul Kriterleri
- **AC-3.5** Kullanıcı kendi rolünü veya durumunu değiştiremez. Test: widget_test.dart, rules.test.mjs

## Kapsam Dışı
Alan düzeyinde okuma kısıtı (Rules desteklemez), kullanıcı silme.

## Çıktılar
firestore.rules (users), firestore-tests/rules.test.mjs
