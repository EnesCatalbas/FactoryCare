# 11. Prompt Driven Development iş akışı

## Görev döngüsü
1. İlgili `prompts/NN-*.md` dosyasını aç; içindeki **Read** listesine göre yalnız gerekli teknik, veri, yetki ve modül dosyalarını oku.
2. Claude Code mevcut projeyi inceleyip hedef ve etkilenecek dosyaları özetler. Önceki çalışan davranışı koruyup kapsamı küçük tutar.
3. Prompt hedefini tek bir bağımlı teslim olarak uygular; schema/rules ihtiyacını UI’dan önce çözer. Rules düzenlemesi, ekran gizleme ile ikame edilmez.
4. İlgili unit/widget/Rules/entegrasyon testleri çalıştırılır; gerçek Firebase konfigürasyonu yoksa çalıştırılamayan kontrol ve sebep açıkça yazılır.
5. Dosya değişikliği, test komutları/sonuçları, kalan sorunlar, doküman sapması raporlanır. Gereksinim değiştiyse ana kaynağı ve izlenebilirlik satırı güncellenir.

## Uygulama sırası
P01 → P02 → P03 → P04 → P05 → P06 → P07 → P08 → P09 → P10 → P11 → P12 → P13. P14 teslim sonrası Türkçe metin düzeltmesi, P15 sunum için demo verisi ekleme, P16 arayüz yenileme ve yeni logo, P17 performans iyileştirmesi, P18 arıza fotoğraflarıdır; beşi de ana sıraya dahil değildir. Bağımlılık için P11 admin ekranı P03 kimlik modelini ve P04 core’u; operasyon promptları P04 ve ilgili schema/Rules kararlarını kullanır. Bir promptu yeniden çalıştırmadan önce git diff ve son rapor incelenir; mevcut çalışan dosya körlemesine ezilmez.

## Değişiklik disiplini
Ana doğruluk kaynakları: schema `04`, erişim `06`, iş akışı `08`, route matrisi `07`. Modül brief’leri bunlara referans verir; aynı şema farklı belgelerde kopyalanmaz. Scope dışı bir öneri, uygulama işi olarak eklenmez; README’deki Storage istisnası dahil ürün kararı güncellenmeden stack genişletilmez. Bildirilen hata ve ortam sorunları `12-issue-log.md` içine kaydedilir. Test başarısızlığı saklanmaz ve “tamamlandı” ifadesi kanıtla sınırlıdır.

## Hazır prompt kontrolü
Prompt dili İngilizce ve tek görev odaklıdır; doküman okuma listesi doğrudan dosya adları içerir; mevcut projeyi inspect etme, ilgisiz değişikliği önleme, authorization/error, test ve kabul kriterleri bulunur. Tekrarlanan mimari anlatımı yoktur. Uygulama sonu promptu rapor/açık issue çıktısı verir; yeni feature eklemez. Şablon ve prompt → kod → test tablosu `prompts/README.md` içindedir. Numaralı kabul kriterleri (`AC-x.y`) ve çıktı listeleri P13 sonrasında, özgün prompt metnine dokunmadan izlenebilirlik için eklenmiştir.
