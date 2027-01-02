# 1, 14, 17 – Kurulum, çekirdek, Türkçe ve hızlı açılış

Kart, tema ve form bileşenleri: Design.md. Gezinme: Navigation.md.

**Amaç:** Boş klasörden Android'e derlenen projeyi, ortak hata ve durum bileşenlerini, Türkçe metin desteğini ve hızlı
açılış kalıbını kurmak.

**Bağlam:** İlk adımdır. Mimari docs/03-technical-architecture.md, şema docs/04-database-design.md içindedir.

## Promptlar

### P-1.1 – Proje iskeleti
```text
factorycare/ klasöründe Flutter Android projesi kur (flutter create --platforms=android
--org com.enescatalbas factorycare). Flutter 3.47.6, Dart ^3.13.5.
- pubspec: açıklama "FactoryCare: fabrika bakım ve arıza yönetimi Android uygulaması.", sürüm 1.0.0+1.
  Bağımlılıklar: flutter_localizations (sdk), cupertino_icons ^1.0.8, firebase_core ^5.3.0,
  firebase_auth ^7.2.0, cloud_firestore ^7.3.0, flutter_riverpod ^3.5.0, go_router ^18.2.1,
  image_picker ^1.2.4. Geliştirme: flutter_test, integration_test, flutter_lints ^6.0.0.
  Varlık: assets/images/emblem.png. Başka paket ve kod üretimi ekleme.
- android/app/build.gradle.kts: namespace ve applicationId com.enescatalbas.factorycare, Java/Kotlin 17,
  release imzası debug anahtarı. Gradle özelliği "e2e" varsa debug derlemeye ".e2e" soneki ver ve Google
  Services eklentisini uygulama; yoksa eklentiyi yalnız google-services.json dosyası varken uygula.
- android/settings.gradle.kts: com.android.application 9.1.0, org.jetbrains.kotlin.android 2.4.0,
  com.google.gms.google-services 4.6.0 (hepsi apply false). gradle-wrapper.properties: Gradle 9.3.1.
- styles.xml ve launch_background.xml Flutter varsayılanıdır (beyaz açılış). AndroidManifest: android:label
  "FactoryCare", adjustResize, singleTop. Yalnız src/debug/AndroidManifest.xml içine, INTERNET izninin yanına
  <application android:usesCleartextTraffic="true"/> ekle: Android testleri yerel emülatörlere HTTP ile bağlanır.
  Ana manifeste ekleme.
- .gitignore: /android/app/google-services.json, firebase-debug.log, firestore-debug.log, ui-debug.log,
  firestore-tests/node_modules/, firestore-tests/demo-seed/accounts.local.json.
- analysis_options.yaml: flutter_lints; build ve platform klasörleri analiz dışında.
- Klasörler: lib/app, lib/core, lib/features/<modül>/{data,models,providers,presentation}, lib/shared.
```

### P-1.2 – Hata türleri ve işlem (transaction)
```text
lib/core/errors/app_exception.dart: AppErrorKind, AppException, ValidationException(fieldErrors) ve
mapFirestoreError. AppException aynen döner; FirebaseException kodları şu mesajlara çevrilir:
- permission-denied: "Bu işlem için yetkiniz yok."
- unauthenticated: "Oturumunuz geçerli değil. Lütfen tekrar giriş yapın."
- unavailable, deadline-exceeded, network-request-failed: "Sunucuya ulaşılamadı. Bağlantınızı kontrol edip
  tekrar deneyin."
- resource-exhausted: "Günlük veri kullanım sınırına ulaşıldı. Lütfen daha sonra tekrar deneyin."
- not-found: "Kayıt bulunamadı veya erişilebilir değil."
- aborted, already-exists: "İşlem başka bir değişiklikle çakıştı. Lütfen tekrar deneyin."
- failed-precondition: "Veri şu anda getirilemiyor. Lütfen daha sonra tekrar deneyin."
- bilinmeyen hata: "Beklenmeyen bir hata oluştu. Lütfen tekrar deneyin."; teknik kod yalnız debugPrint ile yazılır.
lib/shared/firebase/app_transaction.dart: runAppTransaction(db, handler). runTransaction içinde atılan
AppException'ı saklar ve eklenti onu sarsa bile çağırana aynı AppException'ı verir; yeniden denemede sıfırlar.
```

### P-1.3 – Durum görünümleri ve geri bildirim
```text
lib/core/widgets/state_views.dart: LoadingView, EmptyView, ErrorView, AccessDeniedView, AsyncValueView.
- Ortak yerleşim: ortalı, kaydırılabilir, en çok 480 genişlik; 56'lık simge, titleMedium başlık, açıklama, eylemler.
- ErrorView yetki hatasında AccessDeniedView gösterir ve "Tekrar dene" sunmaz; ağ hatasında cloud_off simgesi.
- AsyncValueView yenileme başarısızsa eski veriyi korur ve üstünde "Veriler güncellenemedi; gösterilen
  bilgiler eski olabilir." uyarısı gösterir.
lib/core/widgets/feedback_widgets.dart: ErrorBanner, SuccessBanner, WarningBanner (8 köşe, 12 iç boşluk; hata
errorContainer, diğerleri kendi renginin %12 saydamı), BusyButton (meşgulken kilitli, 20'lik gösterge),
showSuccessSnackBar, showErrorSnackBar
(yüzen, alttan 80 boşluk) ve runWithFeedback (başarı mesajı yalnız işlem başarılıysa; bool döner).
```

### P-14.1 – Türkçe metin desteği
```text
lib/core/text/turkish.dart: appLocale = Locale('tr','TR'), appSupportedLocales, appLocalizationsDelegates
(GlobalMaterialLocalizations.delegates) ve saf fonksiyonlar:
- turkishLower / turkishUpper: İ↔i, I↔ı eşlemesi.
- searchKey: kırp, küçült, ı→i; hem Türkçe hem ASCII marka adları bulunur.
- prefixVariants(terim): Firestore başlangıç araması için {aynısı, ASCII ilk harf büyük, Türkçe ilk harf
  büyük, her kelimesi Türkçe büyük harfle başlayan}.
Hem uygulamanın hem Firebase açılış ekranlarının MaterialApp'i bu yerel ayarı kullanır. Kullanıcı
metninde Dart'ın toLowerCase/toUpperCase'ini kullanma; e-posta ve A-Z kodlar hariç.
```

### P-17.1 – Cihazdaki kopyayla hızlı açılış
```text
lib/core/data/local_copy.dart:
- localCopy(read): hata olursa null döner.
- withLocalCopy(server, local): sunucu ilk kez yüklenirken (değer ve hata yokken) kopyayı gösterir; sunucunun
  sonucu veya hatası her zaman kazanır.
- keepFor(ref, [5 dakika]): autoDispose sağlayıcıyı dinleyici kalmadıktan sonra süre boyunca bellekte tutar.
Kalıp: her repository bir Source alır; "local…RepositoryProvider" Source.cache ile aynı sınıfı kurar.
Liste denetleyicisi sunucu isteğini başlatır, liste boşsa paralel olarak kopyanın ilk sayfasını gösterir.
Boş kopya "kayıt yok" diye gösterilmez; yetki reddinde gösterilen kayıtlar silinir; eski istek _generation
sayacıyla yok sayılır. Arama, yazma öncesi denetim ve referans okumaları kopyayı kullanmaz. Gerçek zamanlı
dinleyici ekleme.
integration_test/performance_test.dart (sayfalar hazır olunca, P-13 adımında yaz): her sayfayı üç kez açar, "PERF
<sayfa> <1.> <2.> <3.>" (ms) yazar; geçme
sınırı yok.
```

## Kabul Kriterleri
- **AC-1.1** Uygulama adı ve Android kimliği FactoryCare'e aittir. Denetim: build.gradle.kts, AndroidManifest.xml
- **AC-1.2** flutter build apk --debug başarılıdır; google-services.json yokken de derlenir.
- **AC-14.1** On iki Türkçe harf görünür, "fi" harfinde i'nin noktası kaybolmaz. Test: turkish_text_test.dart
- **AC-14.2** Yazılan Türkçe metin Firestore'da ve ekranda değişmez. Test: turkish_text_test.dart
- **AC-14.3** Arama Türkçe büyük/küçük harfe uyar, ASCII adları da bulur. Test: turkish_test.dart, turkish_text_test.dart
- **AC-14.4** Uygulama ve hazır pencereler Türkçedir. Test: turkish_test.dart, turkish_text_test.dart
- **AC-14.5** Kaynak dosyalar bozuk harf içermeyen, BOM'suz UTF-8'dir. Test: turkish_test.dart
- **AC-17.1** Liste ve detay önce cihazdaki kopyayı, sonra sunucu sonucunu gösterir. Test: local_copy_test.dart
- **AC-17.2** Boş kopya boş liste olarak gösterilmez. Test: local_copy_test.dart
- **AC-17.3** Sunucu okumayı reddederse kayıtlar ekrandan kalkar. Test: local_copy_test.dart
- **AC-17.4** Oturumda sunucudaki profil belirleyicidir. Test: local_copy_test.dart
- **AC-17.5** Rol değişince açık liste yeni kapsamla yenilenir. Test: local_copy_test.dart
- **AC-17.6** Makine adları birden çok sayfa için bir kez indirilir. Test: local_copy_test.dart
- **AC-17.7** Kopya kullanımı diğer davranışları değiştirmez. Denetim: tüm Flutter testleri, app_flow_test.dart, demo_data_test.dart

## Kapsam Dışı
iOS, web ve masaüstü; Firebase Storage, Cloud Functions ve Blaze; kod üretimi; çevrimdışı yazma; sayfa süresi için geçme
sınırı.

Özgün depodaki ios/, web/, linux/, macos/ ve windows/ klasörleri desteklenmeyen Flutter şablonlarıdır; yalnız ad ve
simgeleri uyarlanmıştır. P-1.1 bunları üretmez; yeniden kurulumda gerekmez ve eksiklikleri hata değildir.

## Çıktılar
pubspec.yaml, android/, lib/main.dart, lib/core/errors/, lib/core/data/, lib/core/text/,
lib/core/widgets/{state_views,feedback_widgets}.dart, lib/shared/firebase/app_transaction.dart
