# Firebase kurulumu (P02) — öğrenci adımları

Bu depoda gerçek bir Firebase projesi, `google-services.json` veya gizli anahtar **yoktur**. Aşağıdaki adımları proje sahibi (öğrenci) Console üzerinden elle yapar. MVP yalnız **Authentication** ve **Cloud Firestore** kullanır (Spark planı). **Storage, Cloud Functions ve Blaze'e bağlı hiçbir hizmet etkinleştirilmez.**

## 1. Console adımları
1. [Firebase Console](https://console.firebase.google.com) → **Add project** (ör. `factorycare-<ad>`). Google Analytics'i kapatın. Planı **Spark** bırakın; faturalandırma bağlamayın.
2. **Project settings → Your apps → Android** ile uygulamayı kaydedin. Paket adı: `com.enescatalbas.factorycare`.
3. `google-services.json` dosyasını indirip `factorycare/android/app/google-services.json` konumuna koyun. Dosya `.gitignore` içindedir; **commit edilmez**. Dosya yokken uygulama derlenir ancak açılışta "Firebase başlatılamadı" hatası gösterir.
4. **Build → Authentication → Sign-in method** → **Email/Password** etkinleştirin. Başka sağlayıcı etkinleştirmeyin.
5. **Build → Firestore Database → Create database** (production mode, bölge: size yakın, ör. `eur3`). Test mode kullanmayın.
6. Kuralları ve indeksleri yayımlayın (`factorycare/` dizininde):
   ```
   firebase login
   firebase use --add          # projenizi seçin (.firebaserc commit edilmeyebilir)
   firebase deploy --only firestore:rules,firestore:indexes
   ```
7. **Storage'a girmeyin / Get started demeyin.** Storage Blaze gerektirir; MVP dışıdır (bkz. `docs/README.md` kapsam kararı).

## 2. İlk Admin (yalnız Console yolu)
Public kayıt her zaman Operator üretir. İlk Admin için: uygulamadan normal kayıt olun → Console'da **Firestore → `users/{uid}`** belgesinde `roleId` alanını `admin` yapın (Console Rules'a tabi değildir). Başka bootstrap yolu yoktur.

## 3. Rules testleri (emülatör)
Gereksinim: Node.js, Firebase CLI ve **JDK 25+** (Android Studio'nun JBR'ı uygundur).
```
cd factorycare/firestore-tests
npm install
cd ..
firebase emulators:exec --only firestore --project demo-factorycare "cd firestore-tests && node --test rules.test.mjs"
```
`demo-` projesi kullanıldığından gerçek bir projeye bağlanılmaz. Emülatör portu `firebase.json` içinde 8085'tir.

### Uçtan uca test (Android, yerel emülatörler)
`integration_test/app_flow_test.dart` gerçek uygulamayı, repository'leri, Auth'u ve Rules'ı çalıştırır: Operator kaydı → arıza → Manager ataması → Technician tamamlama, parça tüketimi ve bakım kaydı → rapor; ayrıca her rol için bütün hedef ekranlar. Test, `google-services.json` içermeyen ayrı bir uygulama (`….factorycare.e2e`) olarak derlenir; gerçek projeye bağlanamaz.
```
flutter build apk --debug --android-project-arg e2e=true -t integration_test/app_flow_test.dart
firebase emulators:exec --only auth,firestore --project demo-factorycare "flutter drive --driver=test_driver/integration_test.dart --target=integration_test/app_flow_test.dart --use-application-binary=build/app/outputs/flutter-apk/app-debug.apk -d <android-emülatör-kimliği>"
```
Türkçe karakter testi için iki komutta da hedefi `integration_test/turkish_text_test.dart` yapın. Android emülatörü gerekir (test bilgisayara `10.0.2.2` ile ulaşır). `flutter test integration_test` kullanmayın: gerçek uygulamayı cihazdan kaldırabilir. Testten sonra normal APK'yı `flutter build apk --debug` ile yeniden derleyin.

## 4. Rules tasarım notları ve varsayımlar
- Varsayılan ret; yalnız `04` dosyasındaki 15 koleksiyon eşleşir, alt koleksiyon yoktur.
- Rol her zaman çağıranın `users/{uid}` belgesinden okunur; `status == 'active'` değilse tüm erişim reddedilir (kullanıcı kendi profilini okuyabilir).
- Kullanıcı `status` değerleri: `active`, `inactive` (spesifikasyon yalnız `active` adını belirtir; `inactive` varsayımdır). Bakım planı: `active|paused|retired`. Makine `status` değerleri `operational|under_maintenance|out_of_service|inactive` (Rules zorlar).
- Kullanıcı e-postası `request.auth.token.email` ile aynı olmalıdır (küçük harfe çevrilerek karşılaştırılır; istemci e-postayı küçük harfle saklamalıdır).
- Operator `fault_reports` sorgusunu mutlaka `where('reporterId', '==', uid)` ile yapmalıdır; filtresiz liste reddedilir.
- Tüm `createdAt`/`updatedAt` alanları istemcide `FieldValue.serverTimestamp()` ile yazılmalıdır (Rules `request.time` ile eşleştirir).
- Hiçbir koleksiyonda fiziksel silme yoktur (rol ve izin tanımları dahil).

## 5. Bilinen sınırlar (P13 sonrası)
- **Teknisyen → bağlı arıza okuma** (04/06/07 ile fark): Rules `fault_reports` → `work_orders` ters aramasını yapamadığından teknisyen arıza belgesini okuyamaz. İş emri formu arıza açıklamasını kopyalar; teknisyen bilgiyi iş emrinde görür. Tam çözüm arıza belgesine atanan teknisyen alanı eklemeyi gerektirir (şema değişikliği; yapılmadı).
- **Sınırlı özet**: Rules alan bazında okuma kısıtlayamaz. Arıza sahibi bağlı iş emrinin, Manager ise aktif teknisyenin `users` belgesinin tamamını okuyabilir; arayüz yalnız gerekli alanları gösterir.
- Rules kod benzersizliğini zorlayamaz; repository yazmadan önce denetler, aynı anda iki kayıt yarışabilir.
- Yedek parça listesi ilk 200 kaydı yükler; kullanıcı adı araması yüklenen sayfalarda çalışır.
- Başlamış iş emri yönetici tarafından yeniden atanamaz veya iptal edilemez.
- Firestore emülatörü eksik dizinleri bildirmez; `test/core/index_coverage_test.dart` sorgu birleşimlerini `firestore.indexes.json` ile karşılaştırır.
- Release APK debug anahtarıyla imzalanır; mağaza dağıtımı için ayrı imzalama gerekir (MVP dışı).
- Windows'ta Flutter eklenti derlemesi için **Developer Mode** (sembolik bağlantı desteği) açık olmalıdır: `start ms-settings:developers`. Smart App Control açıksa release derlemesindeki `gen_snapshot` engellenebilir; debug derleme etkilenmez.
