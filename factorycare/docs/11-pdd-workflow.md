# 11. Prompt Driven Development iş akışı

## Görev döngüsü
1. `prompts/README.md` tablosunda sıradaki satırı aç; **Bağlam** satırında yazan belgeleri oku.
2. Mevcut projeyi incele, hedefi ve etkilenecek dosyaları özetle. Çalışan davranışı koru, kapsamı küçük tut.
3. `P-x.y` promptlarını numara sırasıyla uygula. Şema ve Rules ihtiyacını ekrandan önce çöz; ekranda gizlemek yetki kontrolü değildir.
4. İlgili birim, widget, Rules ve entegrasyon testlerini çalıştır. Çalıştırılamayan denetimi ve nedenini yaz.
5. Değişen dosyaları, test sonuçlarını ve kalan sorunları raporla; kabul kriterlerini (`AC-x.y`) tek tek denetle.

## Uygulama sırası
P-1 → P-14 → P-16 → P-17 → P-2 → P-3 → P-4 → P-5 → P-6 → P-7 → P-8 → P-18 → P-9 → P-10 → P-11 → P-12 → P-13 → P-15.

Numara özelliği gösterir, sıra bağımlılıktan gelir: Türkçe desteği, tema ve kopya kalıbı ekranlardan önce; fotoğraflar iş emri yetkisine bağlı olduğundan P-8'den sonra kurulur.

## Değişiklik disiplini
Her bilginin tek kaynağı vardır: şema `04-database-design.md`, erişim `prompts/Security/`, iş kuralları `prompts/Rules/`, ekranlar `prompts/Screen/`, modüller `prompts/Modules/`. Gereksinim değişirse önce ilgili belge ve prompt, sonra kod ve test güncellenir. Kapsam dışı öneri uygulanmaz. Bildirilen hata ve ortam sorunları `12-issue-log.md` dosyasına yazılır. “Tamamlandı” ifadesi yalnız çalıştırılan testlere dayanır.

## Hazır prompt kontrolü
- Tek bir işi tarif eder ve kopyalanıp verilebilir.
- Dosya yolunu, ana sınıfı, alanları, sınır değerlerini ve kullanıcıya görünen önemli metinleri içerir.
- Yetki, doğrulama ve hata davranışı bellidir; yalnız sırada önce gelen promptlara dayanır ya da geçici çözümü söyler.
- Kabul kriteri ölçülebilir ve onu doğrulayan test yazılıdır.
