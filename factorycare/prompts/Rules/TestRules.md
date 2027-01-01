# 13 – Test ve tamamlama

Test yöntemi ve TEST kimlikleri: `docs/09-testing-strategy.md`.

**Amaç:** Her kabul kriterini otomatik bir teste bağlamak ve ana akışı Android emülatöründe uçtan uca doğrulamak.

**Bağlam:** Her modül kendi testlerini kendi adımında ekler; bu adım ortak altyapıyı ve uçtan uca testi tamamlar.

## Kurallar
- Flutter testleri Firebase'e bağlanmaz: her repository arayüzünün bellekte çalışan bir sahtesi `test/support/` altındadır ve Riverpod override ile verilir.
- Rules ve uçtan uca testler yalnız `demo-factorycare` emülatör projesini kullanır; gerçek projeye yazmaz.
- Test adı karşıladığı kriterin koduyla başlar: `'AC-6.1 valid create saves …'`. Kodu olmayan testler ek durumları denetler.
- Hata düzeltirken Rules gevşetilmez. Çalıştırılmayan denetim raporda açıkça yazılır.

## Promptlar

### P-13.1 – Test altyapısı
```text
test/support/: fake_auth_repository.dart, fake_dashboard_repository.dart, fake_machine_repositories.dart,
fake_fault_repository.dart, fake_fault_photos.dart, fake_work_order_repository.dart, fake_maintenance_repository.dart,
fake_inventory_repository.dart, fake_user_admin_repository.dart, fake_report_repository.dart ve pump_app.dart (bütün
sahteleri override edip uygulamayı istenen kullanıcı, ekran boyutu ve yazı ölçeğiyle
açar). Sahteler gerçek repository'nin doğrulama, kapsam ve çakışma kurallarını uygular; istenen hatayı verebilir, çağrıları sayar.
```

### P-13.2 – Modül testleri
```text
test/widget_test.dart (giriş, kayıt, profil, yönlendirme), test/app/shell_test.dart, test/core/{core,turkish,record_type,
local_copy}_test.dart, test/features/<modül>/…_test.dart. Her modülde: yükleniyor, boş, hata ve yetki reddi; form doğrulama; çift
gönderim; rol kapsamı; 360x640 ekran ve büyük yazıda taşma olmaması.
```

### P-13.3 – İndeks denetimi
```text
test/core/index_coverage_test.dart: uygulamanın ürettiği bütün liste, pano ve rapor sorgularını topla; her birinin
firestore.indexes.json'da birleşik indeksi olduğunu ve firestore.rules'taki koleksiyonların belgelenen 15 koleksiyon
olduğunu denetle.
```

### P-13.4 – Uçtan uca Android testi
```text
integration_test/app_flow_test.dart ve test_driver/integration_test.dart: 10.0.2.2 üzerinden Auth ve Firestore emülatörü; APK
-Pe2e ile derlenir. Sıra: Operator kaydı; rollerin atanması; makine; arıza; iş emri ve atama; teknisyenin başlatması,
parça kullanımı,
tamamlaması, bakım kaydı; arızanın kapatılması; bütün rollerin pano ve rapor sorguları; her hedefin her rolde açılması;
tanım silme.
```

### P-13.5 – Android'de Türkçe metin testi
```text
integration_test/turkish_text_test.dart; emülatör bağlantısı ve çalıştırma P-13.4 ile aynıdır, demo verisi gerekmez.
Rol değişikliği ve ham belge okuma, emülatörün REST adresine "Bearer owner" ile yapılır.
- AC-14.1: temanın yazı stillerinde çÇ ğĞ ıI iİ öÖ şŞ üÜ görünür. "fişi" tr_TR ile çizilince piksel piksel, 'liga'
  özelliği kapalı çizimle aynıdır; en yerel ayarında farklıdır.
- AC-14.2: ekrandan Türkçe adla kayıt ol; Manager olarak Türkçe adlı fabrika, hat, kategori ve makine oluştur; Operator
  olarak ekrandan Türkçe başlık ve açıklamayla arıza bildir. Ad, başlık ve açıklama Firestore'daki ham belgede ve
  pano, arıza detayı ve listesinde harfi harfine aynıdır; makine adı makine listesinde görünür.
- AC-14.3: "Işık", "ışık", "IŞIK" ve "ışı" aramaları "Işık Presi" makinesini bulur.
- AC-14.4: plan formunun tarih penceresinde "Tamam" vardır, "OK" yoktur.
```

### P-13.6 – Android'de arıza fotoğrafı testi
```text
integration_test/fault_photo_test.dart; demo verisini kullanır, bu yüzden P-15 tamamlanınca yaz ve docs/demo-data.md
"Test" bölümündeki gibi çalıştır. Sistem seçicisi yerine faultPhotoPickerProvider hazır fotoğraflarla override edilir.
- AC-18.7, gerçek PhotoShrinker ile: 800x400 PNG aynı boyutta JPEG olur (büyütülmez); ayrıntılı 3200x2400 görsel en
  çok 1280 piksel ve 200 KB olur, oranı korunur; EXIF yönü 6 olan 800x400 JPEG 400x800 olur; görsel olmayan dosya
  PlatformException verir; geçici dosya silinir.
- operator1 ekrandan iki fotoğraflı arıza bildirir: photoCount 2, saklanan bayt gönderilenle aynı; aynı fotoğrafı
  yeniden göndermek hata değildir, üçüncü fotoğraf reddedilir.
- AC-18.6, sunucudan okuyarak: iş emrinden önce technician1 fotoğrafı açamaz, manager açar. Manager arızadan iş emri
  açıp technician1'e atayınca technician1 açar, iş emri detayında büyütür; technician2 ve operator2 açamaz.
```

## Kabul Kriterleri
- **AC-13.1** Kayıttan bakım kaydına ve raporlara ana akış çalışır. Test: `app_flow_test.dart`
- **AC-13.2** Her hedef, rolleri için hatasız açılır. Test: `app_flow_test.dart`
- **AC-13.3** Her sorgunun birleşik indeksi vardır. Test: `index_coverage_test.dart`
- **AC-13.4** Hatalar Rules gevşetilmeden düzeltilir. Test: `rules.test.mjs`
- **AC-13.5** Çalıştırılmayan denetimler listelenir. Denetim: `docs/09-testing-strategy.md`, `docs/firebase-setup.md` §5

## Kapsam Dışı
Yük testi, gerçek proje üzerinde otomatik test, mağaza yayını.

## Çıktılar
`test/`, `integration_test/`, `test_driver/integration_test.dart`, `firestore-tests/rules.test.mjs`
