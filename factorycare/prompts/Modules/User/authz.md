# 11 – Kullanıcı ve rol yönetimi modülü: yetkiler

Erişimin tek kaynağı Authorization.md dosyasıdır; burada modüle özgü kısım yer alır. Modül tanımı: base.md.

**Amaç:** Rol ve durum değişikliğini yalnız Admin'e, başkasının belgesi için açmak.

**Bağlam:** P-3.4 users kuralları, P-2.2 yardımcıları.

## Promptlar

### P-11.3 – Kullanıcı, rol ve izin Rules
```text
firestore.rules:
- users update (Admin): yalnız bilinen alanlar; email değişmez; roleId dört rolden biri; status active/inactive; bölüm ve fabrika
  geçerli ve aktif (değişmeyen eski seçim kalabilir); kendi belgesinde roleId ve status değişmez. get ve list
  kuralları P-3.4'te yazıldı, değişmez. delete yok.
- roles: read aktif kullanıcı; create/update Admin; kimlik dört rolden biri, isSystem true, name dolu, permissionIds isteğe bağlı;
  delete yok.
- permissions: read ve create/update Admin; name, resource, action dolu, description isteğe bağlı; delete yok.
```

## Kabul Kriterleri
- **AC-11.2** Manager'ın kullanıcı yönetimi yoktur. Test: users_test.dart, rules.test.mjs
- **AC-11.3** Admin dahil kimse kendi rolünü değiştiremez. Test: users_test.dart, rules.test.mjs
- **AC-11.5** Manager yalnız aktif teknisyenlerden seçer. Test: users_test.dart, rules.test.mjs

## Kapsam Dışı
permissions belgelerine göre çalışan dinamik yetki; alan düzeyinde okuma kısıtı (Manager teknisyen belgesinin tamamını
okuyabilir, uygulama yalnız ad ve UID'yi kullanır).

## Çıktılar
firestore.rules, firestore-tests/rules.test.mjs
