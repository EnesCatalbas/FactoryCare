# Doğrulama ve kapsam kuralları

Kendi promptu yoktur; modül ve ekran promptlarına bağlam olarak eklenir.

## Doğrulamalar ve atomiklik
Gerekli metinler trim edilip boş olamaz; kodlar kendi kapsamlarında benzersiz olmalıdır. Öncelik `low|normal|high|critical`; arıza durumları `open|triaged|in_progress|resolved|closed|cancelled`; iş emri `open|assigned|in_progress|completed|cancelled`. Bitiş tarihi başlangıçtan önce olamaz; süre ve stok negatif olmaz. Client validation kullanıcı deneyimidir, Rules enforcement değildir. Referanslar yazma öncesi doğrulanır; kritik transaction’da mevcut rol, atama ve bakiye yeniden okunur. Bir transaction başarısızsa ne bakiye ne hareket yarım yazılır.

### Ekrana göre değişen sınırlar
Aynı alanın sınırı iki ekranda farklıdır. Uygulama böyle çalışır; promptlardaki değerleri kendiliğinden eşitleme.

| Alan | Bir ekran | Diğer ekran | Sonuç |
|---|---|---|---|
| Ad soyad | Kayıt ve profil 1–80 (P-3.1) | Admin düzenleme 2–80 (P-11.1) | Tek harfli adı Admin, düzeltmeden kaydedemez |
| Telefon | Profil ≤20 (P-3.1) | Admin düzenleme ≤30 (P-11.1) | Admin daha uzun değer girerse kullanıcı, kısaltmadan profilini kaydedemez |
| Ünvan / görev (`jobTitle`) | Profil ≤60 (P-3.1) | Admin düzenleme ≤80 (P-11.1) | Telefonla aynı |
| Depo adı / kodu | Tanımlar ≤100 / ≤30 (P-6.3) | Stok ekranı ≤80 / ≤20 (P-10.1) | Uzun değer yalnız Tanımlar ekranından girilir |

## Doğrulama ve kayıt hatası mesajları
Metinler aynen kullanılır; testler bir kısmını birebir arar. `{…}` yerine değer gelir. Ekran metinleri `Screen/` dosyalarında, Auth hata kodları P-3.2'de, Firestore hata kodları P-1.2'de, rapor dizini hatası P-12.2'dedir; burada yinelenmez.

- Doğrulayıcılar metni kırpıp (parola hariç) denetler ve ilk hatayı, hata yoksa null döndürür. Tablodaki sıra denetim sırasıdır.
- **Alan hatası** `ValidationException` içinde alan adıyla gelir ve alanın altında gösterilir; genel mesajı `Lütfen işaretli alanları düzeltin.` olur.
- Diğer hatalar yazılan `AppErrorKind` türünde `AppException`'dır ve formun üstünde veya SnackBar'da gösterilir.

### Form doğrulamaları

| Doğrulayıcı / alan | Mesajlar |
|---|---|
| Auth (P-3.1): ad soyad | `Ad soyad boş bırakılamaz.`<br>`Ad soyad en fazla 80 karakter olabilir.` |
| Auth: e-posta | `E-posta adresi gerekli.`<br>`Geçerli bir e-posta adresi girin.` |
| Auth: parola (girişte yalnız ilki) | `Parola gerekli.`<br>`Parola en az 8 karakter olmalı.` |
| Auth: parola tekrarı / telefon / ünvan | `Parolalar eşleşmiyor.`<br>`Geçerli bir telefon numarası girin.`<br>`Ünvan en fazla 60 karakter olabilir.` |
| Makine (P-6.1): ad | `Makine adı gerekli.`<br>`Makine adı en fazla 100 karakter olabilir.` |
| Makine: kod | `Makine kodu gerekli.`<br>`Makine kodu 2-30 karakter olmalı.`<br>`Kod yalnızca A-Z harfleri (Ç, Ğ, İ, Ö, Ş, Ü olmadan), rakam, nokta, tire ve alt çizgi içerebilir.` |
| Makine: hat / kategori | `Üretim hattı seçin.`<br>`Makine kategorisi seçin.` |
| Makine: Üretici, Model, Seri numarası (100), Notlar (1000) | `{alan} en fazla {sınır} karakter olabilir.` |
| Makine: devreye alma | `Devreye alma tarihi gelecekte olamaz.` |
| Tanım (P-6.3): ad | `Ad gerekli.`<br>`Ad en fazla 100 karakter olabilir.` |
| Tanım: kod / hatta fabrika | `Kod gerekli.`<br>`Kod en fazla 30 karakter olabilir.`<br>`Fabrika seçin.` |
| Arıza (P-7.1) ve iş emri (P-8.1): başlık | `Başlık gerekli.`<br>`Başlık en az 3 karakter olmalı.`<br>`Başlık en fazla 120 karakter olabilir.` |
| Arıza, iş emri ve bakım: makine | `Makine seçin.` |
| Arıza: açıklama | `Açıklama gerekli.`<br>`Açıklama en az 10 karakter olmalı.`<br>`Açıklama en fazla 2000 karakter olabilir.` |
| Arıza: çözüm özeti | `Çözüm özeti gerekli.`<br>`Çözüm özeti en fazla 2000 karakter olabilir.` |
| İş emri: açıklama / termin | `Açıklama en fazla 2000 karakter olabilir.`<br>`Termin tarihi geçmişte olamaz.` |
| İş emri: tamamlama özeti | `Tamamlama özeti gerekli.`<br>`Özet en fazla 2000 karakter olabilir.` |
| Bakım planı (P-9.1): ad | `Plan adı gerekli.`<br>`Plan adı en az 3 karakter olmalı.`<br>`Plan adı en fazla 120 karakter olabilir.` |
| Bakım planı: aralık | `Aralık gün olarak tam sayı olmalı.`<br>`Aralık 0'dan büyük olmalı.`<br>`Aralık en fazla 3650 gün olabilir.` |
| Bakım planı: sonraki bakım | `Sonraki bakım tarihi gerekli.`<br>`Sonraki bakım tarihi geçmişte olamaz.` |
| Bakım planı: açıklama / görevler | `Açıklama en fazla 1000 karakter olabilir.`<br>`En fazla 30 görev girilebilir.`<br>`Her görev en fazla 200 karakter olabilir.` |
| Bakım kaydı: özet | `Bakım özeti gerekli.`<br>`Bakım özeti en az 3 karakter olmalı.`<br>`Bakım özeti en fazla 2000 karakter olabilir.` |
| Bakım kaydı: süre | `Süre dakika olarak 0 veya daha büyük tam sayı olmalı.`<br>`Süre en fazla 10000 dakika olabilir.` |
| Parça (P-10.1): ad | `Parça adı gerekli.`<br>`Parça adı en az 2 karakter olmalı.`<br>`Parça adı en fazla 120 karakter olabilir.` |
| Parça: kod | `Parça kodu gerekli.`<br>`Parça kodu en fazla 40 karakter olabilir.` |
| Parça: birim | `Birim gerekli.`<br>`Birim en fazla 20 karakter olabilir.` |
| Parça: eşik / açıklama | `Yeniden sipariş eşiği sayı olmalı.`<br>`Eşik 0 veya daha büyük olmalı.`<br>`Açıklama en fazla 500 karakter olabilir.` |
| Depo (stok ekranı): ad | `Depo adı gerekli.`<br>`Depo adı en fazla 80 karakter olabilir.` |
| Depo (stok ekranı): kod | `Depo kodu gerekli.`<br>`Depo kodu en fazla 20 karakter olabilir.` |
| Stok hareketi: parça / depo | `Parça seçin.`<br>`Depo seçin.` |
| Stok hareketi: miktar | `Miktar sayı olmalı.`<br>`Miktar 0'dan büyük olmalı.`<br>`Miktar en fazla 1.000.000 olabilir.` |
| Stok hareketi: düzeltme gerekçesi / not | `Düzeltme için gerekçe yazın.`<br>`Not en fazla 300 karakter olabilir.` |
| Kullanıcı (P-11.1): ad soyad | `Ad soyad gerekli.`<br>`Ad soyad en az 2 karakter olmalı.`<br>`Ad soyad en fazla 80 karakter olabilir.` |
| Kullanıcı: telefon / görev | `Telefon en fazla 30 karakter olabilir.`<br>`Telefon yalnız rakam ve + ( ) - içerebilir.`<br>`Görev en fazla 80 karakter olabilir.` |
| Kullanıcı: rol / durum | `Rol dört sabit rolden biri olmalı.`<br>`Durum geçersiz.` |
| Rol ve izin: açıklama | `Açıklama gerekli.`<br>`Açıklama en fazla 300 karakter olabilir.` |

### Kayıt ve yetki hataları

| İşlem / durum | Tür veya alan | Mesaj |
|---|---|---|
| Kayıt olma: profil yazılamadı | `profile-incomplete` | `Hesabınız oluşturuldu ancak profiliniz kaydedilemedi. Lütfen giriş yapın; profil kurulumu tamamlanacaktır.` |
| Eksik profili oluşturma: hesapta e-posta yok | `no-email` | `Hesabınızda e-posta bulunamadı. Lütfen çıkış yapıp tekrar kayıt olun.` |
| Profil güncelleme: oturum yok | `no-session` | `Oturum bulunamadı. Lütfen tekrar giriş yapın.` |
| Gösterge / rapor: rolün sorgusu yok | permissionDenied | `Bu bilgi rolünüz için gösterilmiyor.`<br>`Bu rapor rolünüz için gösterilmiyor.` |
| Makine: hat yok / devre dışı | alan `productionLineId` | `Seçilen üretim hattı artık mevcut değil.`<br>`Seçilen üretim hattı devre dışı.` |
| Makine: kategori yok / devre dışı | alan `categoryId` | `Seçilen makine kategorisi artık mevcut değil.`<br>`Seçilen makine kategorisi devre dışı.` |
| Makine: kod kullanılıyor | alan `code` | `Bu kod başka bir makinede kullanılıyor.` |
| Makine güncelleme: kayıt yok | notFound | `Makine bulunamadı veya silinmiş.` |
| Tanım: fabrika / bölüm yok | alan `factoryId`, `departmentId` | `Seçilen fabrika artık mevcut değil.`<br>`Seçilen bölüm artık mevcut değil.` |
| Tanım: kod kullanılıyor (hat / diğer türler) | alan `code` | `Bu kod fabrikada başka bir hatta kullanılıyor.`<br>`Bu kod zaten kullanılıyor.` |
| Tanım silme: kayıt yok | notFound | `Kayıt bulunamadı.` |
| Tanım silme: hâlâ aktif / kullanılıyor | validation | `Silmek için önce kaydı devre dışı bırakın.`<br>`Bu kayıt kullanıldığı için silinemez. Kullanan kayıt türü: {türler, virgülle}.` |
| Arıza, iş emri, bakım: makine yok | alan `machineId` | `Seçilen makine bulunamadı.` |
| Makine devre dışı: arıza / iş emri / plan oluşturma | alan `machineId` | `Bu makine devre dışı; arıza bildirilemez.`<br>`Bu makine devre dışı; iş emri açılamaz.`<br>`Bu makine devre dışı; plan oluşturulamaz.` |
| Arıza değerlendirme: kayıt yok | notFound | `Arıza kaydı bulunamadı.` |
| Arıza değerlendirme: izinsiz geçiş | validation | `Kayıt başka biri tarafından güncellenmiş olabilir: "{şimdiki}" durumundan "{yeni}" durumuna geçilemez. Sayfayı yenileyin.` |
| Arıza değerlendirme: closed veya cancelled kayıt | validation | `Kapatılmış veya iptal edilmiş kayıt değiştirilemez.` |
| İş emri: teknisyen yok veya pasif | alan `assignedTechnicianId` | `Seçilen teknisyen bulunamadı veya artık aktif değil.` |
| İş emri oluşturma: kaynak arıza yok | validation | `Kaynak arıza kaydı bulunamadı.` |
| İş emri, stok hareketi, bakım kaydı: iş emri yok | notFound | `İş emri bulunamadı.` |
| İş emri işlemi ve bakım kaydı: iş artık başkasında | permissionDenied | `Bu iş emri artık size atanmış değil.` |
| İş emri: durum beklenenden farklı | validation | `İş emri siz işlem yaparken güncellendi (şimdiki durum: "{durum}"). Güncel hali yüklendi; lütfen tekrar deneyin.` |
| İş emri planlama: completed, cancelled | validation | `Tamamlanmış veya iptal edilmiş iş emri değiştirilemez.` |
| İş emri planlama: başlamış işte teknisyen | validation | `Başlamış işin teknisyeni değiştirilemez.` |
| İş emri iptali: open, assigned dışında | validation | `Başlamış veya kapanmış iş emri iptal edilemez.` |
| Bakım planı: kayıt yok | notFound | `Plan bulunamadı.` |
| Bakım planı: retired plan düzenleme | validation | `Emekli plan değiştirilemez.` |
| Bakım planı: izinsiz geçiş | validation | `"{şimdiki}" durumundan "{yeni}" durumuna geçilemez.` |
| Bakım planı: durum beklenenden farklı | validation | `Plan siz işlem yaparken güncellendi (şimdiki durum: "{durum}"). Güncel hali yüklendi.` |
| Bakım kaydı: yetkisiz rol / iş emrisiz veya plan seçen teknisyen | permissionDenied | `Bakım kaydı oluşturma yetkiniz yok.`<br>`Teknisyen yalnız kendisine atanmış tamamlanmış iş emri için kayıt oluşturabilir.` |
| Bakım kaydı: iş tamamlanmamış | validation | `Bakım kaydı yalnız tamamlanmış iş emri için oluşturulabilir (şimdiki durum: "{durum}").` |
| Bakım kaydı: makine uyuşmuyor (iş emri / plan) | validation | `İş emrinin makinesi kayıttaki makineyle uyuşmuyor.`<br>`Planın makinesi kayıttaki makineyle uyuşmuyor.` |
| Bakım kaydı: işin kaydı var | validation | `Bu iş emri için bakım kaydı zaten oluşturulmuş.` |
| Bakım kaydı: plan aktif değil | validation | `Plan "{durum}" durumda; bakım kaydı yalnız aktif plana eklenebilir.` |
| Parça: kod kullanılıyor | alan `code` | `Bu parça kodu zaten kullanılıyor.` |
| Depo: kod kullanılıyor | alan `code` | `Bu depo kodu zaten kullanılıyor.` |
| Parça ve stok hareketi: depo yok | alan `warehouseId` | `Depo bulunamadı.` |
| Depo aktif/pasif: depo yok | notFound | `Depo bulunamadı.` |
| Stok hareketi: yetkisiz rol / iş emrisiz veya çıkış dışı teknisyen | permissionDenied | `Stok hareketi oluşturma yetkiniz yok.`<br>`Teknisyen yalnız atanmış işte parça kullanımı kaydedebilir.` |
| Stok hareketi: parça yok | notFound | `Yedek parça bulunamadı.` |
| Stok hareketi: iş teknisyene atanmamış | permissionDenied | `Bu iş emri size atanmış değil.` |
| Stok hareketi: teknisyenin işi uygun durumda değil | validation | `Parça kullanımı yalnız başlamış veya tamamlanmış işte kaydedilebilir (şimdiki durum: "{durum}").` |
| Stok hareketi: iş emri iptal | validation | `İptal edilmiş iş emrine parça kullanımı kaydedilemez.` |
| Stok hareketi: bakiye değişti | validation | `Stok bakiyesi siz işlem yaparken değişti (güncel: {miktar} {birim}). Güncel bakiye yüklendi; miktarı kontrol edip yeniden deneyin.` |
| Stok hareketi: pasif parça | validation | `Pasif parçada giriş/çıkış yapılamaz; yalnız düzeltme yapılabilir.` |
| Stok hareketi: bakiye yetmiyor | validation | `Stok yetersiz: mevcut {miktar} {birim}, istenen {miktar} {birim}.` |
| Kullanıcı güncelleme: kayıt yok | notFound | `Kullanıcı bulunamadı.` |
| Kullanıcı güncelleme: başkası değiştirdi | validation | `Kullanıcı siz düzenlerken başka biri tarafından güncellendi. Güncel bilgileri yükleyip değişikliği yeniden yapın.` |
| Kullanıcı güncelleme: kendi rolü veya durumu | permissionDenied | `Kendi rolünüzü veya durumunuzu değiştiremezsiniz.` |
| Rol açıklaması: tanım yok | notFound | `Rol tanımı bulunamadı; önce eksik tanımları oluşturun.` |

## Yetki ve kapsam
`Security/Authorization.md` tek yetki kaynağıdır. UI kontrolü yardımcıdır, Firestore Rules zorunludur. Filtre arayüzü güvenlik sınırı sayılmaz. Rapor/özet yalnız kullanıcının okuyabildiği belge kümesinden üretilir. Uygulama çapında çok fabrika izolasyonu MVP gereksinimi değildir; bu kapsam genişletilirse kurallar/sorgular ayrıca tasarlanmalıdır.
