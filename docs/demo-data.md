# Demo verisi (tekstil fabrikası)

`factorycare/firestore-tests/demo-seed/` içindeki geliştirme betiği, sunum için kurgusal "Anadolu Tekstil (Demo)" fabrikasını Firestore'a ekler. Uygulamanın parçası değildir ve açılışta çalışmaz.

## Nasıl çalışır
- Normal istemci SDK'sını kullanır; **her yazma canlı Security Rules denetiminden geçer**. Servis hesabı anahtarı, Admin SDK veya kural değişikliği yoktur.
- Her kaydı, uygulamada onu oluşturan rol kendi oturumuyla yazar: Operator arızayı bildirir, Manager iş emri açar, Technician işi yürütür ve parça kullanır.
- Kullanıcı oluşturmaz, rol değiştirmez, hiçbir kaydı silmez. Hesapların rolü uygun değilse hiçbir şey yazmadan durur.
- Demo kayıtlarının belge kimliği `demo_` (iş emri bakım kaydında `wo_demo_`), kodu `DEMO-` ile başlar.
- Kimlikler sabittir: yeniden çalıştırınca yalnız eksik kayıtlar eklenir. Demo sırasında yapılan değişiklikler geri alınmaz.

## Oluşan kayıtlar
| Koleksiyon | Adet | İçerik |
|---|---|---|
| `factories` / `departments` / `production_lines` | 1 / 5 / 5 | İplik, dokuma, boya-terbiye, konfeksiyon, yardımcı tesisler |
| `machine_categories` / `machines` | 6 / 14 | 11 çalışıyor, 1 bakımda, 1 hizmet dışı, 1 devre dışı |
| `fault_reports` | 9 | 2 açık, 2 değerlendirildi, 2 işlemde, 1 çözüldü, 1 kapatıldı, 1 iptal |
| `work_orders` | 7 | 1 açık, 1 atandı, 2 devam ediyor, 3 tamamlandı |
| `maintenance_plans` / `maintenance_records` | 3 / 7 | 1 vadesi geçmiş, 1 yaklaşan, 1 duraklatılmış plan |
| `warehouses` / `spare_parts` / `stock_movements` | 2 / 10 / 19 | 12 giriş, 1 sayım düzeltmesi, 6 kullanım; 3 parça eşik değerinde |

## 1. Hesapları hazırlama (bir kez)
Yedi hesap gerekir; var olan uygun hesaplar kullanılabilir. Admin hesabı kullanılmaz ve değişmez.

1. Eksik hesapları uygulamadaki **Kayıt ol** ekranından açın. Hepsi Operator olarak başlar.
2. Admin olarak girip **Kullanıcılar** ekranından bir hesabı **Bakım Yöneticisi**, üç hesabı **Teknisyen** yapın. Üç hesap Operatör kalır.
3. `node demo-seed/run.mjs --check` ile denetleyin. Komut e-postaları ilk seferde sorup `accounts.local.json` dosyasına kaydeder (git'e girmez, parola içermez); eksik veya rolü yanlış hesapları tek tabloda gösterir ve hiçbir kayıt yazmaz.

Örnek adlar: Ayşe Yıldız (yönetici), Çağrı Işık, Şükrü Öztürk, Gülşen İnce (teknisyen), Oğuz Kılıç, İpek Şahin, Ümit Doğan (operatör).

## 2. Çalıştırma
Gereksinim: Node.js, `firestore-tests` içinde bir kez `npm install` ve `android/app/google-services.json`. `factorycare/firestore-tests` klasöründe:
```
node demo-seed/run.mjs            # yalnız ne oluşacağını gösterir, bağlanmaz
node demo-seed/run.mjs --check    # yalnız yedi hesabı ve rollerini denetler
node demo-seed/run.mjs --seed     # proje kimliği onayı ve parolaları sorar, yazar, doğrular
node demo-seed/run.mjs --verify   # yalnız okur ve doğrular
```
Parolalar yazılırken görünmez ve kaydedilmez. Yarıda kesilirse aynı `--seed` komutunu yeniden çalıştırın.

## Sınırlar
- Rules oluşturma zamanını sunucu saatine sabitler. Bu yüzden arızalar ve iş emirleri **betiğin çalıştığı günün** tarihini taşır; yalnız plan bakımları, stok girişleri ve terminler farklı günlere yayılır. Betiği sunumdan bir-iki gün önce çalıştırın.
- Rules operasyon kayıtlarını silmeye izin vermez: demo verisi uygulamadan kaldırılamaz (yalnız kullanılmayan tanımlar silinebilir). Gerekirse `demo_` belgeleri Console'dan elle silinir.

## Test (yalnız yerel emülatör)
`factorycare/` içinde:
```
firebase emulators:exec --only auth,firestore --project demo-factorycare "node --test firestore-tests/demo-seed/emulator-check.mjs"
```
Test; yanlış rolü, yarıda kesilmeyi, ikinci çalıştırmayı, referansları, stok bakiyelerini ve rol kapsamlarını denetler. `integration_test/demo_data_test.dart` aynı veriyi Android'de her rolle açar: APK'yı `firebase-setup.md` §3'teki gibi bu hedefle derleyin, emülatör komutunda önce `DEMO_KEEP=1` ile bu testi, ardından `flutter drive` komutunu çalıştırın.

`integration_test/fault_photo_test.dart` aynı veriyle ve aynı yöntemle arıza fotoğraflarını denetler.

`integration_test/performance_test.dart` aynı veriyle her sayfanın açılış süresini ölçer ve `PERF <sayfa> <1.> <2.> <3. açılış>` (ms) yazar; aynı yöntemle çalıştırılır. Mobil ağ gecikmesi için 8085 önüne gecikmeli bir TCP ara sunucusu koyup derlemede `--dart-define=FIRESTORE_PORT=<port>` verin. Süreler debug derlemeye aittir; sürümleri yalnız aynı, ısınmış cihazda karşılaştırın.
