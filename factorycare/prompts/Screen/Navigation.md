# 4 – Gezinme ve ekran akışı

**Amaç:** Role göre gezinme menüsünü, bütün rotaları ve oturum/rol yönlendirmesini kurmak.

**Bağlam:** P-3.3 oturum durumu, P-1.3 durum görünümleri, P-16 tema. Rota koruması yalnız kullanıcı deneyimidir; asıl yetki Rules'tadır.

## Ekranlar
Her ekranın ayrı bir rotası vardır. Erişim `Security/Authorization.md` ile eşleşir.

| Ekranlar | Dosya |
|---|---|
| 1 Splash, 2 Login, 3 Register, 4 Forgot Password | [AuthScreen.md](AuthScreen.md) |
| 5 Dashboard | [DashboardScreen.md](DashboardScreen.md) |
| 6 User Profile, 23 Settings | [ProfileScreen.md](ProfileScreen.md) |
| 7 User Management, 8 User Detail/Edit, 9 Role & Permission | [UserScreen.md](UserScreen.md) |
| 10 Machine List, 11 Machine Detail, 12 Machine Create/Edit | [MachineScreen.md](MachineScreen.md) |
| 24 Definitions | [DefinitionsScreen.md](DefinitionsScreen.md) |
| 13 Fault Report List, 14 Fault Report Create, 15 Fault Report Detail | [FaultScreen.md](FaultScreen.md) |
| 16 Work Order List, 17 Work Order Detail | [WorkOrderScreen.md](WorkOrderScreen.md) |
| 18 Maintenance Plan, 19 Maintenance Record | [MaintenanceScreen.md](MaintenanceScreen.md) |
| 20 Spare Parts & Inventory, 21 Stock Movement | [InventoryScreen.md](InventoryScreen.md) |
| 22 Reporting | [ReportScreen.md](ReportScreen.md) |

## Ana akışlar
- **Operator:** makine → arıza bildir → kendi arızasını izle.
- **Manager:** arıza → iş emri aç ve teknisyen ata → bakım planı → rapor.
- **Technician:** atanan iş → başlat → parça kullan → tamamla → bakım kaydı.
- **Admin:** kullanıcı, rol ve tanımlar; bütün operasyon.

## Promptlar

### P-4.1 – Hedefler ve rol erişimi
```text
lib/core/navigation/app_destinations.dart: AppDestination(route, label, icon, roles, primary, hiddenFor) ve
AppDestinations. Menü sırası (simge: Icons adı; kayıt türü olanlar P-16.2'deki simgeyi kullanır):
  Panel /dashboard (dashboard), Makineler /machines, Arızalar /faults: bütün roller
  İş Emirleri /work-orders, Bakım Planları /maintenance-plans, Yedek Parça ve Stok /inventory: Operator dışında
  Raporlar /reports (bar_chart): bütün roller; Tanımlar /definitions (account_tree): Admin/Manager
  Kullanıcılar /users (group), Roller ve İzinler /roles (admin_panel_settings): yalnız Admin
- Alt çubuk (primary): Panel, Makineler, Arızalar, İş Emirleri. Teknisyenin menüsünde Arızalar görünmez ama
  rotası açıktır.
- canAccess(rol, yol): /faults/new teknisyene kapalı; /machines/new, /machines/:id/edit, /work-orders/new,
  /maintenance-plans/new, /maintenance-plans/:id/edit, /inventory/new, /inventory/:id/edit yalnız Admin/Manager;
  kalanında hedefin rol listesi; tanımsız yol serbest (ör. /profile).
```

### P-4.2 – Router
```text
lib/app/router.dart: routerProvider (GoRouter, başlangıç /splash, sessionProvider değişince yenilenir).
sessionRedirect: hazır oturum /splash ve giriş sayfalarından /dashboard'a, yetkisiz yoldan /access-denied'a;
çıkış yapılmış oturum korumalı yoldan /login'e; yükleniyor/eksik/engelli/hatalı oturum her zaman /splash'e.
Kabuk dışı: /splash, /login, /register, /forgot-password, /profile, /settings.
ShellRoute (AppShell) içinde:
/dashboard; /machines, /machines/new, /machines/:id, /machines/:id/edit;
/faults, /faults/new?machineId=, /faults/:id; /work-orders, /work-orders/new?faultId=&machineId=, /work-orders/:id;
/maintenance-plans, /maintenance-plans/new?machineId=, /maintenance-plans/records,
/maintenance-plans/record/new?workOrderId=&planId=&machineId=, /maintenance-plans/:id, /maintenance-plans/:id/edit;
/inventory?low=true, /inventory/new, /inventory/movements, /inventory/movements/new?partId=&workOrderId=&type=,
/inventory/:id, /inventory/:id/edit; /reports; /definitions; /users, /users/:uid, /users/:uid/edit; /roles; /access-denied.
Filtreli listeler ValueKey(sorgu) ile kurulur, filtre sorgu parametresinden okunur. Bilinmeyen yol: "Aradığınız
sayfa bulunamadı." ve "Panele dön". Modülü henüz yazılmamış rota yerine geçici EmptyView koy, modül adımında değiştir.
```

### P-4.3 – Kabuk
```text
lib/app/app_shell.dart: AppShell(location, child): üst çubukta seçili hedefin adı; yan menüde lacivert
UserAccountHeader (ad, e-posta, rol), rolün bütün hedefleri, ayırıcı, "Profilim", "Ayarlar", "Çıkış yap"; altta
NavigationBar yalnız birincil hedeflerde görünür. Oturum hazır değilse yalnız gösterge.
360x640 ekranda ve 1,3 kat yazıda taşma olmamalı.
```

## Kabul Kriterleri
- **AC-4.1** Oturumu kapalı kullanıcı korumalı rotaya ulaşmaz. Test: `shell_test.dart`
- **AC-4.2** Her rol yalnız kendi hedeflerini görür. Test: `core_test.dart`
- **AC-4.3** Yetki hatası başka hata gibi gösterilmez; başarısız yazma başarı göstermez. Test: `core_test.dart`
- **AC-4.4** Kabuk küçük ekrana ve büyük yazıya sığar. Test: `shell_test.dart`

## Kapsam Dışı
Alan adına bağlı derin bağlantı, bildirimden açılma, tablet için yan gezinme çubuğu.

## Çıktılar
`lib/core/navigation/app_destinations.dart`, `lib/app/router.dart`, `lib/app/app_shell.dart`
