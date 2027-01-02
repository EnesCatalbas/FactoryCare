# 11 – Kullanıcı ve rol yönetimi modülü

Yetkiler: authz.md. Ekranlar: UserScreen.md.

**Amaç:** Admin'in kullanıcı profillerini, rol ve durum atamasını ve dört sabit rolün tanımlarını yönetmesi.

**Bağlam:** P-3.1 AppUser, P-9.3 PagedController, P-6.3 fabrika ve bölüm kataloğu.

## Promptlar

### P-11.1 – Modeller, katalog ve doğrulama
```text
lib/features/users/models/user_admin.dart: roleLabel, UserFilters(roleId, status; fromQuery), AdminUserInput, RoleDefinition,
PermissionDefinition, DefinitionCatalog: dört sistem rolü ve 17 izin (kimlik "kaynak.eylem"; ad, açıklama ve rol başına izinler
aşağıdaki "Rol ve izin kataloğu" listesinde).
lib/features/users/data/user_admin_validation.dart: ad 2–80, telefon ≤30 (rakam + ( ) - boşluk), görev ≤80, tanım
açıklaması 1–300,
rol dört rolden biri, durum active/inactive.
```

### P-11.2 – Kullanıcı yönetimi repository ve sağlayıcılar
```text
lib/features/users/data/user_admin_repository.dart: listUsers (rol/durum filtresi, displayName sırası, 20), getUser, updateUser,
listRoles, listPermissions (resource sırası, 200), updateRoleDescription, updatePermissionDescription, seedMissingDefinitions
(yalnız eksik rol/izin belgelerini tek batch'te oluşturur, sayısını döndürür).
updateUser transaction'ı: updatedAt düzenleyicinin gördüğünden farklıysa durur; kendi rolünü/durumunu değiştirmeyi reddeder; boş
isteğe bağlı alanı siler; e-postaya dokunmaz. Kullanıcı oluşturma ve silme yoktur.
lib/features/users/providers/user_admin_providers.dart: isAdmin, userDetail(uid), roleDefinitions, permissionDefinitions,
UserListController (PagedController; yalnız Admin'de sorgu).
```

## Rol ve izin kataloğu
```text
  admin (Yönetici): Kullanıcı, rol ve tüm operasyon verilerini yönetir.
      izinler: hepsi
  maintenance_manager (Bakım Yöneticisi): Arıza, iş emri, bakım planı ve stok operasyonlarını yönetir.
      izinler: machines.read, machines.manage, faults.read, faults.triage, work_orders.read, work_orders.manage,
      maintenance.read, maintenance.manage, maintenance.record, inventory.read, inventory.manage, reports.read
  technician (Teknisyen): Kendisine atanan işi yürütür, bakım kaydı ve parça kullanımı girer.
      izinler: machines.read, work_orders.read, work_orders.execute, maintenance.read, maintenance.record,
      inventory.read, inventory.consume
  operator (Operatör): Makine görüntüler ve arıza bildirir; kendi bildirimlerini izler.
      izinler: machines.read, faults.create, faults.read

  machines.read → Makineleri görüntüle
  machines.manage → Makineleri yönet
  faults.create → Arıza bildir
  faults.read → Arızaları görüntüle
  faults.triage → Arızaları değerlendir
  work_orders.read → İş emirlerini görüntüle
  work_orders.manage → İş emirlerini yönet
  work_orders.execute → Atanan işi yürüt
  maintenance.read → Bakımı görüntüle
  maintenance.manage → Bakım planlarını yönet
  maintenance.record → Bakım kaydı oluştur
  inventory.read → Stoku görüntüle
  inventory.manage → Stoku yönet
  inventory.consume → Parça kullanımı kaydet
  reports.read → Raporları görüntüle
  users.manage → Kullanıcıları yönet
  roles.manage → Rol tanımlarını yönet
```

## Kabul Kriterleri
- **AC-11.4** Tam olarak dört sabit rol vardır. Test: users_test.dart, rules.test.mjs

## Kapsam Dışı
Özel rol tasarımı, kullanıcı oluşturma/silme, parola sıfırlatma, e-posta değiştirme.

## Çıktılar
lib/features/users/{models,data,providers}/
