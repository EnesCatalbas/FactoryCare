# Kayıt kuralları

Kendi promptu yoktur; modül ve ekran promptlarına bağlam olarak eklenir.

## Organizasyon ve kayıtlar
- Bir makine bir üretim hattına, hat bir fabrikaya bağlıdır; referans varlığı bulunmadan belge oluşturulamaz.
- Arıza mevcut makineyi ve Auth UID sahibi `reporterId` değerini taşır. Public user role Operator’tır.
- Yöneticinin arızayı iş emrine dönüştürmesi kaynağa `sourceFaultReportId` bağlar; aynı arıza için tekrar iş emri gerekiyorsa kullanıcı mevcut işi görüp açık karar verir.
- İş emri sıfır veya bir teknisyene atanabilir. Atama yalnız Admin/Manager; teknisyen yalnız kendisine atanmış işi günceller.
- Plan, makine, aralık ve sonraki tarihi tanımlar; tamamlanan bakım `maintenance_records` içine yeni, tarihsel kayıt olarak yazılır.
- Bakım parça tüketimi, iş emri ve bakım kaydıyla bağlanan `out` stock movement üretir. Stok bakiyesi negatif olamaz; bakiyeyi doğrudan düzenleme yoktur.
- Fabrika, bölüm, hat, kategori ve depo ancak devre dışıysa ve hiçbir kayıt kullanmıyorsa kalıcı silinir. Devre dışı tanım yeni kayıtta seçilemez; onu kullanan kayıtlar değişmez.
- Arıza, iş emri, maintenance record ve stock movement geçmişi sessizce silinmez. İptal/kapatma veya dengeleyici hareket kullanılır.
