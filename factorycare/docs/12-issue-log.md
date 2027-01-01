# 12. Sorun günlüğü

Geliştirme ve kurulum sırasında bildirilen, tekrarlanabilecek veya öğretici sorunların kısa kaydıdır. `prompts/` planlı teslimleri, bu dosya sorun bildirimlerini tutar. Kayıtlardaki `P13`, `P14` gibi numaralar `prompts/Original/` içindeki promptlardır.

## Hangi mesaj nereye yazılır?
| Durum | Yer |
|---|---|
| Hata, kurulum veya ortam sorunu | Bu dosyaya kısa kayıt |
| Kendi kabul ölçütleri ve testleri olan kapsamlı düzeltme (örnek: P14) | Numaralı prompt; buradan bağlantı verilir |
| Yeni özellik veya gereksinim değişikliği | Önce ilgili şartname, sonra numaralı prompt |
| Commit isteği, soru, kısa onay | Belgelenmez |

## Kayıt biçimi
Kayıtlar `ISSUE-NN` ile sırayla numaralanır. **Prompt** özgün mesajdır ve düzeltilmez; parola, e-posta ve gizli bilgi yazılmaz. Doğrulanmamış neden veya sonuç açıkça belirtilir.

## ISSUE-01 — APK telefonda açılmıyor
- **Prompt:** "app-debug.apk dosyasını android cihazıma yükledim fakat açılmıyor."
- **Tekrar:** "birkaç güncelleme yaptım özellikle arayüzle ilgili. fakat şuan apk cihazımda açılmıyor." Neden aynıydı; arayüz değişikliğiyle ilgisi yoktu.
- **Neden:** APK, Flutter motorunu (`libflutter.so`) yalnız emülatör işlemcisi x86_64 için içeriyordu. Telefonların ARM işlemcisi için motor yoktu; uygulama kurulsa da başlayamazdı. Dosyanın, uygulama emülatörde çalıştırılırken üzerine yazıldığı düşünülüyor; bu kesinleşmedi.
- **Çözüm:** APK, ARM desteğiyle yeniden derlendi. Kaynak kod değişmedi.
- **Doğrulama:** Yeni APK'da arm64-v8a, armeabi-v7a ve x86_64 motorlarının bulunduğu kontrol edildi. Tekrarda aynı APK boş bir x86_64 emülatörde çökmeden açıldı. Kullanıcı yeni APK'yı telefonuna kurdu ve uygulama açıldı.
- **Önlem:** `app-debug.apk` telefona kopyalanmaz; emülatörde her çalıştırma onu değiştirebilir. `factorycare/` içinde (PowerShell) telefon için ayrı dosya üretin: `flutter build apk --debug --target-platform android-arm,android-arm64,android-x64; if ($?) { New-Item -ItemType Directory -Force build/phone; Copy-Item build/app/outputs/flutter-apk/app-debug.apk build/phone/FactoryCare-telefon.apk }`
- **İlgili:** P13

## ISSUE-02 — Emülatörde Türkçe harfler yazılamıyor
- **Prompt:** "gerekli kullanıcıları kayıt ederken yine türkçe harf sorunu ile karşılaştım. sorunun uygulamada mı yoksa kullandıgım emilatorde mi oldugunu tespit et."
- **Neden:** Sorun uygulamada değil, emülatördedir: bilgisayar klavyesinden gelen Türkçe harfleri düşürüyor. Android'in kendi Ayarlar aramasında da `şiğüıöç` yalnız `i` olarak göründü.
- **Çözüm:** Uygulamada değişiklik gerekmedi. Metni Windows'tan kopyalayıp yapıştırmak veya emülatörün ekran klavyesini Türkçe Q ile kullanmak önerildi; bu iki yol uçtan uca denenmedi.
- **Doğrulama:** Sorun FactoryCare dışında da görüldü. Uygulamanın Türkçe metni doğru kaydedip gösterdiği `turkish_text_test.dart` ile test edilir.
- **Önlem:** Türkçe harf sorununda önce aynı metni başka bir uygulamada deneyin.
- **İlgili:** P14, P15
