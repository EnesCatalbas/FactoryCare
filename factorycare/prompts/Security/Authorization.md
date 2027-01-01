# 2 – Firebase temeli ve yetkilendirme

Roller, erişim matrisi ve Firestore Rules gereksinimleri için tek yetki kaynağı. Kayıt ve oturum: [Authentication.md](Authentication.md).

**Amaç:** Firebase bağlantısını, 15 koleksiyonun varsayılan-ret Rules temelini, indeksleri ve Rules test ortamını kurmak.

**Bağlam:** P-1 proje iskeleti. Alanlar `docs/04-database-design.md`, Firebase Console adımları `docs/firebase-setup.md` içindedir. Her koleksiyonun ayrıntılı Rules promptu ilgili modülün `authz.txt` dosyasındadır.

## Dört rol (tam liste)
| Rol | İzin özeti |
|---|---|
| Admin | Tüm modüller/kayıtlar; kullanıcı ve rol/izin yönetimi; operasyonel kayıt yönetimi. |
| Maintenance Manager | Arıza, iş emri, teknisyen ataması, bakım planı/kaydı, makine ve stok işlemleri, operasyon raporları. Kullanıcı rolü/permission tanımı yönetemez. |
| Technician | Yalnız atanmış iş emirleri ve ilgili makine/arıza bilgisi; izinli durum/not güncelleme; tamamlanmış bakım ve parça tüketimi kaydı. Kullanıcı/rol yönetemez. |
| Operator | Açık kayıt, kendi profilini güncelleme, yetkili makine bilgisini okuma, arıza açma ve yalnız kendi arızalarını izleme. Başka kullanıcı/operasyon yönetimi yok. |

## Erişim matrisi
| Kaynak/işlem | Admin | Manager | Technician | Operator |
|---|---|---|---|---|
| `users` | read, düzenleme, rol atama ve deaktivasyon; silme yok | sınırlı teknisyen listeleme/atama için read; rol/profile yönetimi yok | kendi profil read/update izinli alanlar | kendi profil read/update izinli alanlar |
| `roles` | oluştur/düzenle; silme yok | read | read | read |
| `permissions` | oluştur/düzenle; silme yok | erişim yok | erişim yok | erişim yok |
| Fabrika, bölüm, hat, kategori, depo | oluştur/düzenle/deactivate; devre dışı ve kullanılmayanı sil | oluştur/düzenle/deactivate | read | read (depo hariç) |
| Makine, parça | oluştur/düzenle/deactivate | oluştur/düzenle/deactivate | read | makine read |
| `fault_reports` | create, tüm read, iş akışı; silme yok | create, tüm read, iş akışı; silme yok | read yok; atanan iş emrindeki bilgi ve arıza fotoğrafları | create, own read, sınırlı own update |
| `fault_reports/photos` | read; kendi açık arızasına create | read; kendi açık arızasına create | bağlı iş emri kendisine atanmışsa read | own read; kendi açık arızasına create |
| `work_orders` | create, tüm read, planlama alanlarını update; silme yok | create, tüm read, planlama alanlarını update; silme yok | assigned work read ve dar update | kendi arızası ile bağlantılı sınırlı iş özeti read |
| `maintenance_plans` | create/read/update; silme yok | create/read/update; silme yok | read (bütün planlar) | erişim yok |
| `maintenance_records`,`stock_movements` | tüm read; kayıt/stoğu yönetir | tüm read; bakım/stoğu yönetir | assigned work ile create; ilgili read; update/delete yok | read yok |
| `dashboard`,`reporting` | tüm kapsam | operasyon kapsamı | kendi atamaları | kendi arızaları ve genel makine bilgisi |

## Firestore Rules gereksinimleri
1. Varsayılan ret; Auth zorunlu. Her write’da `request.auth.uid`, belge sahibi ve `users/{uid}` aktif rol kontrolü.
2. User create yalnız Auth sahibi UID ve izinli alanlar/Operator sabiti; self-update alan listesiyle sınırlı; rol güncellemesi Admin-only.
3. Work order read/update koşulu `assignedTechnicianId == request.auth.uid`; update’te yalnız izinli durum, started/completed zaman ve iş özeti alanları değişebilir; atama/makine/öncelik değişemez.
4. Operator arıza read sorgusu owner alanına (`reporterId`) göre kısıtlanmalı; yalnız kendi belgelerine query. Rules filtre değildir: sorgu tüm kayıtları kapsayabilecekse reddedilir.
5. Operasyonel enum, zorunlu alan ve immutable alanlar create/update bazında doğrulanır. Bakım/stok geçmişinde update/delete kapalı veya alan bazında daraltılır.
6. Rules belge başına sınırlı `get` ile rol kontrolü yapar; Firestore Rules koleksiyon sorgusu yapamaz. Bu nedenle `roles/permissions` dokümanını değiştirmek tek başına yetki yükseltmez; gerçek erişim matrisi Rules’ta sabit ve denetlenebilir kalır.

## Promptlar

### P-2.1 – Firebase başlatma ve koleksiyon adları
```text
lib/main.dart: ProviderScope içinde FactoryCareApp. lib/app/app.dart: FactoryCareApp({firebaseInitializer}),
FirebaseStartupGate çocuğu olarak MaterialApp.router (başlık "FactoryCare", tr_TR, buildAppTheme, routerProvider;
P-4.2'ye kadar tek rotalı geçici bir router).
lib/app/firebase_startup.dart: initializeFirebase = Firebase.initializeApp(); FirebaseStartupGate yüklenirken
gösterge, hatada cloud_off simgesi, "Firebase başlatılamadı", açıklama ve yeniden başlatan "Tekrar dene".
lib/shared/firebase/firestore_collections.dart: FirestoreCollections (15 koleksiyon, all listesi; photos alt
koleksiyonu listede değil) ve RoleIds (admin, maintenance_manager, technician, operator; publicRegistration = operator).
google-services.json repoya eklenmez; firebase_options dosyası kullanılmaz.
```

### P-2.2 – Rules iskeleti ve yardımcılar
```text
firestore.rules (rules_version '2'): koleksiyon bazında izin, en sonda match /{document=**} için ret.
Yardımcılar: signedIn, hasProfile, isActive (profil status == 'active'), hasRole, isAdmin, isManager,
isTechnician, isOperator, isStaff (Admin veya Manager), roleIds; keysAre(d, zorunlu, isteğe bağlı) yalnız
bilinen alanlara izin verir; nonEmpty, optString, optTimestamp; createStamps (createdAt ve updatedAt ==
request.time), updateStamps (createdAt değişmez, updatedAt == request.time); unchanged(alan), onlyChanges(liste);
docExists, optRef; defRef/optDefRef (referans var ve ya değişmemiş ya da isActive == true);
definitionDeleteOk (Admin ve isActive == false); isPriority; workOrderOf, assignedToMe(iş emri kimliği).
Rol her zaman çağıranın users/{uid} belgesinden okunur; roles/permissions belgeleri yetki vermez.
```

### P-2.3 – İndeksler ve emülatör
```text
firebase.json: rules, indexes; auth 9099, firestore 8085, ui kapalı, singleProjectMode.
firestore.indexes.json: COLLECTION kapsamlı birleşik indeksler, fieldOverrides boş. docs/04-database-design.md'deki
başlangıç indekslerini yaz. Yeni filtre ve sıralama birleşimi ekleyen her prompt kendi indeksini bu dosyaya ekler;
P-13.3 testi eksik kalmadığını denetler.
Rules ve indeksleri gerçek projeye kendiliğinden dağıtma; proje sahibinin onayını iste.
```

### P-2.4 – Rules testleri
```text
firestore-tests/package.json: @firebase/rules-unit-testing ^5 ve firebase ^12; test komutu
firebase emulators:exec --only firestore --project demo-factorycare "node --test".
rules.test.mjs: gerçek projeye bağlanmaz. Kimliksiz, profilsiz ve pasif kullanıcıyı, bilinmeyen koleksiyonu,
her rolün izinli ve reddedilen işlemlerini dener. Sonraki her authz.txt promptu bu dosyaya olumlu ve olumsuz test ekler.
```

## Kabul Kriterleri
- **AC-2.1** Başarısız Firebase başlangıcı görünür ve yeniden denenir. Test: `widget_test.dart`
- **AC-2.2** Erişim varsayılan olarak reddedilir; bilinmeyen koleksiyon dahil. Test: `rules.test.mjs`
- **AC-2.3** Kayıt yalnız kendi UID'siyle aktif Operator oluşturur. Test: `rules.test.mjs`
- **AC-2.4** Yalnız belgelenen 15 üst koleksiyon ve `photos` alt koleksiyonu vardır. Test: `widget_test.dart`, `index_coverage_test.dart`

## Kapsam Dışı
Storage, Cloud Functions, Admin SDK, dinamik izin motoru, çok fabrika izolasyonu, otomatik dağıtım.

## Çıktılar
`firestore.rules`, `firestore.indexes.json`, `firebase.json`, `firestore-tests/`, `lib/main.dart`, `lib/app/app.dart`, `lib/app/firebase_startup.dart`, `lib/shared/firebase/firestore_collections.dart`
