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

## 4. Rules tasarım notları ve varsayımlar
- Varsayılan ret; yalnız `04` dosyasındaki 15 koleksiyon eşleşir, alt koleksiyon yoktur.
- Rol her zaman çağıranın `users/{uid}` belgesinden okunur; `status == 'active'` değilse tüm erişim reddedilir (kullanıcı kendi profilini okuyabilir).
- Kullanıcı `status` değerleri: `active`, `inactive` (spesifikasyon yalnız `active` adını belirtir; `inactive` varsayımdır). Bakım planı: `active|paused|retired`. Makine `status` enum'u P06'da tanımlanır; Rules şimdilik boş olmayan metin ister.
- Kullanıcı e-postası `request.auth.token.email` ile aynı olmalıdır (küçük harfe çevrilerek karşılaştırılır; istemci e-postayı küçük harfle saklamalıdır).
- Operator `fault_reports` sorgusunu mutlaka `where('reporterId', '==', uid)` ile yapmalıdır; filtresiz liste reddedilir.
- Tüm `createdAt`/`updatedAt` alanları istemcide `FieldValue.serverTimestamp()` ile yazılmalıdır (Rules `request.time` ile eşleştirir).
- Hiçbir koleksiyonda fiziksel silme yoktur (yalnız rol belgesi silme Admin'e açıktır ve `isSystem` ise reddedilir).

## 5. Bilinen sınırlar (sonraki promptlarda çözülecek)
- **Teknisyen → bağlı arıza okuma** (04/06): Rules `fault_reports` → `work_orders` ters aramasını yapamaz; şimdilik reddedilir. P07/P08'de arıza belgesine izinli bir alan eklenerek (ör. atanan teknisyen) ve 04 güncellenerek çözülmeli.
- **Stok bakiyesi**: `spare_parts.quantityOnHand` doğrudan değiştirilemez (Rules reddeder). Bakiye + `stock_movements` transaction'ı P10'da, Rules'ın doğrulayabileceği bir tasarımla (ör. deterministik hareket kimliği) eklenecek.
- **Durum geçişleri**: Arıza için yalnız enum + "resolved için özet" kuralı vardır; tam geçiş matrisi P07'de, iş emri için Technician geçişleri (`assigned→in_progress→completed`) şimdiden zorlanır.
- **Sınırlı özet**: Arıza sahibinin iş emrini "sınırlı özet" okuması alan bazında kısıtlanamaz; belgenin tamamı okunur. UI yalnız özeti göstermelidir.
- Rules eşsizlik (kod benzersizliği) ve referans bütünlüğünü (silmede bağlı kayıt) zorlayamaz; yazma öncesi repository doğrulaması gerekir.
- Windows'ta Flutter eklenti derlemesi için **Developer Mode** (sembolik bağlantı desteği) açık olmalıdır: `start ms-settings:developers`.
