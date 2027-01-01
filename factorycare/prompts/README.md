# FactoryCare – Prompt Driven Development (PDD) kılavuzu

Bu klasör, FactoryCare Android uygulamasını boş bir klasörden başlayarak kurmak için sırayla verilecek promptları içerir. Kod değişecekse önce ilgili prompt güncellenir, ardından kod ona göre üretilir veya düzenlenir.

> **Özgün promptlar hakkında:** Uygulamanın temel iskeleti `prompts/Original/` klasöründeki promptlarla geliştirilmiştir. Projenin ilerleyen aşamalarındaki güncellemeler ve PDD formatına uyum için promptlar daha sonra Türkçe ve daha uygun bir formatta güncellenmiştir. Belirtilen yoldaki promptlar, geliştirme sürecinin geçmişini gösteren “eski versiyon” kaydıdır; mevcut PDD kapsamında değerlendirilmesine gerek yoktur.

## Yöntem
1. **Belirle:** Gereksinim, şema ve kurallar `docs/` ile bu klasörde yazılır.
2. **Prompt ver:** Her alt adımın kopyalanabilir bir `P-x.y` bloğu vardır. Her prompt tek bir işe odaklanır (model, repository, ekran, Rules veya test).
3. **Üret:** Promptlar yapay zekâ asistanına sırayla verilir; asistan her seferinde yalnız o adımı yapar.
4. **Doğrula:** `flutter analyze`, `flutter test`, Rules testleri; gerekiyorsa Android derlemesi.
5. **İzle:** Her kabul kriteri `AC-x.y` kodu taşır; onu doğrulayan testin adı bu kodla başlar. Aşağıdaki tablo prompt, dosya ve test eşleşmesini tutar.

## Prompt şablonu
| Bölüm | İçerik |
|---|---|
| **Amaç** | Adımın hedefi |
| **Bağlam** | Önce tamamlanması gereken promptlar ve okunacak belgeler |
| **Promptlar** | `P-x.y` kodlu, kopyalanabilir metinler |
| **Bölüm sırası**, **Ekran metinleri** | Yalnız ekran dosyalarında: karmaşık ekranların yukarıdan aşağıya sırası ve aynen kullanılacak metinler |
| **Kabul Kriterleri** | `AC-x.y` kodlu, doğrulanabilir maddeler ve testi |
| **Kapsam Dışı** | Bilerek yapılmayanlar |
| **Çıktılar** | Üretilen dosyalar |

## Genel kurallar (tüm promptlara eklenen sistem bağlamı)
```text
Sen deneyimli bir Flutter geliştiricisisin. FactoryCare projesinde çalışıyorsun.
- Yığın: Flutter/Dart (null-safe), firebase_auth, cloud_firestore, flutter_riverpod, go_router, Material 3. Hedef Android.
- Yapı: lib/app, lib/core, lib/features/<modül>/{models,data,providers,presentation}, lib/shared. Ek katman, kod üretimi
  veya belgelenmemiş paket ekleme.
- Kod, dosya ve Firestore adları İngilizce; kullanıcının gördüğü bütün metinler Türkçe ve UTF-8.
- Yetki Firestore Security Rules ile sağlanır; ekranda gizlemek güvenlik değildir. Açık kayıt her zaman Operator oluşturur.
  Kimse kendi rolünü değiştiremez. Yetki kaynağı Security/Authorization.md, şema docs/04-database-design.md.
- Yalnız ücretsiz Spark planı: Authentication ve Firestore. Storage, Cloud Functions, Admin SDK ve yeni koleksiyon yok. Tek
  yükleme arıza fotoğrafıdır.
- Her ekranda yükleniyor, boş, hata ve başarı durumu; her formda doğrulama ve çift gönderim koruması bulunur.
- Repository arayüzü + Firestore uygulaması yaz; hataları mapFirestoreError ile AppException'a çevir; teknik hata gösterme.
- Sorgular sayfalı ve indekslidir; gerçek zamanlı dinleyici kullanma. createdAt ve updatedAt sunucu zamanıdır.
- Mevcut çalışan kodu koru, ilgisiz dosyayı değiştirme. Parola, anahtar veya gerçek proje yapılandırmasını repoya ekleme;
  Rules ve indeksleri onaysız dağıtma.
- Promptta verilen dosya, sınıf, alan adlarını, tırnak içindeki metinleri ve ekran dosyasındaki "Ekran metinleri" ile
  "Bölüm sırası" bölümlerini aynen kullan; kalanını bu kurallara uygun yaz.
  Ana dosyaların başına "// P-x.y – başlık" yorumu, test adlarının başına "AC-x.y" kodu koy.
- Sonunda flutter analyze ve flutter test çalıştır; değişen dosyaları, sonuçları ve çalıştırılamayan denetimleri bildir.
```

## Projeyi kurma
1. Flutter 3.47.6, Android Studio (JDK dahil), Node.js ve Firebase CLI kurun. Ücretsiz bir Firebase projesi açın: [`docs/firebase-setup.md`](../docs/firebase-setup.md).
2. Boş bir `factorycare/` klasörüne `CLAUDE.md`, `docs/` ve bu `prompts/` klasörünü koyun. Aşağıdaki "Hazır verilen dosyalar" tablosundakileri de özgün depodan alın.
3. Aşağıdaki tabloyu **Sıra** sütununa göre izleyin. Her adımda o satırdaki dosyaları ve yukarıdaki sistem bağlamını verin, sonra `P-x.y` bloklarını numara sırasıyla uygulatın. Harfli promptlar (`P-8.7a`, `b`, `c`) aynı numaranın parçalarıdır; ayrı ayrı verilir, kodda ortak numarayla (`// P-8.7`) anılır. Ekran adımında dosyanın "Bölüm sırası" ve "Ekran metinleri" bölümlerini de prompta ekleyin. `Rules/` dosyaları ve `Screen/Design.md` her ekran adımına eklenir.
4. Hazır dosyaları P-1.1 iskeleti kurulur kurulmaz, ilk derleme ve testten önce yerlerine kopyalayın. `emblem.png` `pubspec.yaml` içinde tanımlıdır; dosya yokken derleme ve testler hata verir.
5. Her adımdan sonra kabul kriterlerini testlerle doğrulayın. Rules ve indeksleri kendi projenize siz dağıtın.

Bir ekran henüz yazılmamış bir modüle bağlanıyorsa geçici `EmptyView` konur ve o modülün adımında tamamlanır. Örnek: arıza detayındaki iş emri bölümü 8, fotoğraf alanı 18, iş emrindeki bakım ve parça kartları 9 ve 10 numaralı kümede. `integration_test/` altındaki testler bütün modüller gerektirdiğinden 13 ve 15 numaralı kümelerden sonra çalıştırılır.

### Hazır verilen dosyalar
Bu dosyalar promptlarla üretilmez; yolları `factorycare/` klasörüne göredir.

| Dosya | Neden | Yoksa |
|---|---|---|
| `assets/images/emblem.png` | Amblem görseli | Aynı yola kendi PNG dosyanızı koyun; dosya zorunludur |
| `android/app/src/main/res/` altında `mipmap-*/ic_launcher.png`, `drawable-*/ic_launcher_foreground.png`, `drawable-*/ic_launcher_monochrome.png` | Uygulama simgesi | Flutter'ın varsayılan simgesi kalır; P-16.4'teki uyarlanır simge XML'i eklenmez |
| `pubspec.lock` | Paketlerin sınanmış sürümleri | `flutter pub get` daha yeni uyumlu sürümler seçebilir |
| `firestore-tests/demo-seed/data.mjs` | Aynı demo kayıtları (isteğe bağlı) | P-15.1 aynı sayıda ama farklı adlı kayıt üretir; P-15.4 testleri o kimliklere göre yazılır |

Ekran metinleri ve karmaşık ekranların bölüm sırası `Screen/` dosyalarındadır. Bazı doğrulama ve repository hata metinleri ile boşluk, hizalama gibi yerleşim ayrıntıları geliştiriciye bırakılmıştır; bu yüzden sonuç işlevce aynı, görünüşte küçük farklarla çıkabilir.

## Sıra ve izlenebilirlik
Numara özelliği, **Sıra** yapım sırasını gösterir. Yollar `factorycare/` klasörüne göredir.

| Sıra | # | Prompt kümesi | Üretilen ana dosyalar | Testler |
|---|---|---|---|---|
| 1 | 1 | [Core](Modules/Core/base.txt): kurulum, hata ve durum bileşenleri | `android/`, `pubspec.yaml`, `lib/core/errors/`, `lib/core/widgets/` | `core_test.dart` |
| 2 | 14 | [Core](Modules/Core/base.txt): Türkçe | `lib/core/text/turkish.dart` | `turkish_test.dart`, `turkish_text_test.dart` |
| 3 | 16 | [Design](Screen/Design.md) | `lib/app/app_theme.dart`, `lib/core/widgets/` | `core_test.dart`, `record_type_test.dart` |
| 4 | 17 | [Core](Modules/Core/base.txt): hızlı açılış | `lib/core/data/local_copy.dart` | `local_copy_test.dart`, `performance_test.dart` |
| 5 | 2 | [Authorization](Security/Authorization.md) | `firestore.rules`, `firestore.indexes.json`, `firebase.json`, `lib/app/firebase_startup.dart` | `rules.test.mjs`, `widget_test.dart` |
| 6 | 3 | [Auth](Modules/Auth/base.txt), [yetki](Modules/Auth/authz.txt), [Authentication](Security/Authentication.md), [giriş ekranları](Screen/AuthScreen.md), [profil](Screen/ProfileScreen.md) | `lib/features/auth/` | `widget_test.dart`, `session_test.dart`, `unit_test.dart` |
| 7 | 4 | [Navigation](Screen/Navigation.md) | `lib/app/router.dart`, `lib/app/app_shell.dart`, `lib/core/navigation/` | `shell_test.dart`, `core_test.dart` |
| 8 | 5 | [Dashboard](Modules/Dashboard/base.txt), [yetki](Modules/Dashboard/authz.txt), [ekran](Screen/DashboardScreen.md) | `lib/features/dashboard/` | `dashboard_test.dart` |
| 9 | 6 | [Machine](Modules/Machine/base.txt), [yetki](Modules/Machine/authz.txt), [makine ekranları](Screen/MachineScreen.md), [tanımlar](Screen/DefinitionsScreen.md) | `lib/features/machines/` | `machine_test.dart`, `definitions_test.dart` |
| 10 | 7 | [Fault](Modules/Fault/base.txt), [yetki](Modules/Fault/authz.txt), [ekran](Screen/FaultScreen.md) | `lib/features/faults/` | `fault_test.dart` |
| 11 | 8 | [WorkOrder](Modules/WorkOrder/base.txt), [yetki](Modules/WorkOrder/authz.txt), [ekran](Screen/WorkOrderScreen.md) | `lib/features/work_orders/` | `work_order_test.dart` |
| 12 | 18 | Arıza fotoğrafları: P-18.x blokları [Fault](Modules/Fault/base.txt), [yetki](Modules/Fault/authz.txt) ve [ekran](Screen/FaultScreen.md) dosyalarında | `lib/features/faults/`, `MainActivity.kt`, `PhotoShrinker.kt` | `fault_photo_test.dart` |
| 13 | 9 | [Maintenance](Modules/Maintenance/base.txt), [yetki](Modules/Maintenance/authz.txt), [ekran](Screen/MaintenanceScreen.md) | `lib/features/maintenance/` | `maintenance_test.dart` |
| 14 | 10 | [Inventory](Modules/Inventory/base.txt), [yetki](Modules/Inventory/authz.txt), [ekran](Screen/InventoryScreen.md) | `lib/features/inventory/` | `inventory_test.dart` |
| 15 | 11 | [User](Modules/User/base.txt), [yetki](Modules/User/authz.txt), [ekran](Screen/UserScreen.md) | `lib/features/users/` | `users_test.dart` |
| 16 | 12 | [Report](Modules/Report/base.txt), [yetki](Modules/Report/authz.txt), [ekran](Screen/ReportScreen.md) | `lib/features/reporting/` | `reporting_test.dart` |
| 17 | 13 | [TestRules](Rules/TestRules.md): test altyapısı ve uçtan uca akış (P-13.6, 18. sıradan sonra) | `test/`, `integration_test/`, `firestore-tests/` | `app_flow_test.dart`, `index_coverage_test.dart`, `turkish_text_test.dart`, `integration_test/fault_photo_test.dart` |
| 18 | 15 | [DemoData](Modules/DemoData/base.txt) | `firestore-tests/demo-seed/` | `emulator-check.mjs`, `demo_data_test.dart` |

Yetki satırlarının testi `firestore-tests/rules.test.mjs` içindedir. 13. kümedeki P-13.1 sahte repository'leri, her modülün kendi adımında o modül için yazılır. Gereksinim → ekran → test bağlantısı: [`docs/02-functional-requirements.md`](../docs/02-functional-requirements.md).

## Klasörler
```
prompts/
├─ Security/   Authentication.md, Authorization.md
├─ Modules/    her modül için base.txt ve authz.txt; Core ve DemoData yalnız base.txt
├─ Screen/     ekran grupları, Navigation.md, Design.md
├─ Rules/      RecordRules.md, StatusRules.md, ValidationRules.md, TestRules.md
└─ Original/   eski versiyon: ilk geliştirme promptları (İngilizce, P01–P18)
```

`Modules/` altındaki dosyalar düz metindir (`.txt`), diğerleri Markdown'dır (`.md`). Düz metin dosyalarında her `P-x.y` promptu `----- PROMPT BAŞI -----` ile `----- PROMPT SONU -----` satırları arasındadır.

Çelişkide yetki için `Security/Authorization.md`, durum ve doğrulama için `Rules/` geçerlidir. Gereksinim değişirse önce bu dosyalar, sonra kod ve test güncellenir.
