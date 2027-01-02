# 15 – Demo verisi

Çalıştırma adımları ve kayıt sayıları: docs/demo-data.md.

**Amaç:** Sunum için kurgusal "Anadolu Tekstil (Demo)" fabrikasını, her kaydı uygulamada onu oluşturan rolün hesabıyla ve
Rules denetiminden geçirerek eklemek.

**Bağlam:** Bütün modüller (P-2–P-12, P-18) ve Rules. Uygulamanın parçası değildir, açılışta çalışmaz.

## Promptlar

### P-15.1 – Senaryo verisi
```text
firestore-tests/demo-seed/data.mjs: kurgusal "Anadolu Tekstil (Demo)" fabrikasının 88 kaydını dışa aktar. Kimlikler sabittir:
belge kimliği demo_, kod DEMO- ile başlar. Adlar ve metinler gerçekçi, Türkçe ve kurgusal olsun.
- 7 hesap anahtarı: manager, technician1–3, operator1–3 (yalnız rol; e-posta ve parola içermez).
- 1 fabrika; 5 bölüm ve 5 hat (iplik, dokuma, boya-terbiye, konfeksiyon, yardımcı tesisler); 6 kategori; 2 depo.
- 14 makine: 11 operational, 1 under_maintenance, 1 out_of_service, 1 inactive.
- 9 arıza, üç operatöre dağıtılmış: 2 open, 2 triaged, 2 in_progress, 1 resolved, 1 closed, 1 cancelled; her öncelikten
  en az bir örnek.
- 7 iş emri, 6'sı arızadan: 1 open, 1 assigned, 2 in_progress, 3 completed (özet ve süreyle); işler üç teknisyene dağılır.
- 3 bakım planı: 1 vadesi geçmiş, 1 yaklaşan, 1 paused. 7 bakım kaydı: 4'ü plan geçmişi, 3'ü tamamlanan iş emirlerinden.
- 10 yedek parça ve 19 hareket: 12 giriş, 1 sayım düzeltmesi, 6 iş emri kullanımı; sonunda 3 parça eşik değerinde.
- Geçmiş tarihler, betiğin çalıştığı güne göre gün sayısıyla tutulur. Koleksiyon başına beklenen sayıları da ekle.
```

### P-15.2 – Yazma ve doğrulama
```text
demo-seed/seed.mjs (firebase istemci SDK'sı): her hesap için ayrı oturum (bellekte kalıcılık).
- Her kaydı, uygulamada onu oluşturan rol yazar ve Rules denetiminden geçer. Admin SDK, servis hesabı ve kural gevşetme
  yok; kullanıcı oluşturma, rol değiştirme, silme ve var olan kaydın üzerine yazma yok. Admin hesabı kullanılmaz.
- Hesap denetimi: yedi hesabın profili aktif ve rolü doğru olmalı; biri uymuyorsa hiçbir şey yazma, hepsini adıyla bildir.
- Yazma sırası: fabrika, bölüm, hat, kategori, makine, depo, parça, stok girişleri (manager); planlar ve geçmiş bakım kayıtları;
  arızalar (bildiren operatör, open); iş emirleri (manager, arıza değerlendirmesiyle); teknisyen işi başlatır, parça kullanır,
  tamamlar, bakım kaydını yazar; manager arızayı hedef durumuna adım adım getirir.
- Demo dışı bir kayıt DEMO- ile başlayan kod kullanıyorsa yazmadan dur.
- Her adım uygulamadaki geçişi ve transaction'ı izler. Var olan belge atlanır; yarıda kalan kayıt yalnız kendi akışında
  ilerletilir.
- verify: koleksiyon sayıları, referanslar, parça bakiyesi = hareketlerin toplamı, rol kapsamları.
```

### P-15.3 – Komut
```text
demo-seed/run.mjs: seçenek yoksa yalnız planı yazar, bağlanmaz. --check hesapları denetler; --seed önce proje kimliğinin elle
yazılmasını ister, yazar ve doğrular; --verify yalnız okur. Proje ayarı android/app/google-services.json'dan okunur. E-postalar
accounts.local.json'a (git dışı) kaydedilir; parolalar görünmeden sorulur, kaydedilmez ve yazdırılmaz; yanlış parola yalnız o
hesap için yeniden sorulur. accounts.example.json yalnız örnek adres içerir.
```

### P-15.4 – Testler
```text
demo-seed/emulator-check.mjs: Auth ve Firestore emülatöründe yanlış rolü, yarıda kesilmeyi, ikinci çalıştırmayı, var olan
kayıtların korunmasını ve verify sonucunu dener. DEMO_KEEP=1 veriyi bırakır.
integration_test/demo_data_test.dart: aynı veriyi Android'de Manager, Technician, Operator ve Admin ile açar; her rol
kendi kapsamını görür.
```

## Kabul Kriterleri
- **AC-15.1** 88 kayıt geçerli referans ve doğru stok bakiyesiyle oluşur. Test: emulator-check.mjs
- **AC-15.2** Yarıda kalan çalıştırma tamamlanır; ikinci çalıştırma bir şey yazmaz. Test: emulator-check.mjs
- **AC-15.3** Var olan kayıt değişmez; her yeni kayıt demo olarak işaretlidir. Test: emulator-check.mjs
- **AC-15.4** Eksik hesap, yanlış parola ve yanlış rol adıyla bildirilir; yanlış rolle hiçbir şey yazılmaz. Test:
  emulator-check.mjs
- **AC-15.5** Her rol Android uygulamasında demo verisinin kendi kapsamını görür. Test: demo_data_test.dart

## Kapsam Dışı
Hesap açma, demo verisini silme, geçmiş tarihli arıza (Rules oluşturma zamanını sunucu saatine sabitler).

## Çıktılar
firestore-tests/demo-seed/{data,seed,run,emulator-check}.mjs, accounts.example.json,
integration_test/demo_data_test.dart
