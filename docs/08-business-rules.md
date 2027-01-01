# 8. İş kuralları

## Organizasyon ve kayıtlar
- Bir makine bir üretim hattına, hat bir fabrikaya bağlıdır; referans varlığı bulunmadan belge oluşturulamaz.
- Arıza mevcut makineyi ve Auth UID sahibi `reporterId` değerini taşır. Public user role Operator’tır.
- Yöneticinin arızayı iş emrine dönüştürmesi kaynağa `sourceFaultReportId` bağlar; aynı arıza için tekrar iş emri gerekiyorsa kullanıcı mevcut işi görüp açık karar verir.
- İş emri sıfır veya bir teknisyene atanabilir. Atama yalnız Admin/Manager; teknisyen yalnız kendisine atanmış işi günceller.
- Plan, makine, aralık ve sonraki tarihi tanımlar; tamamlanan bakım `maintenance_records` içine yeni, tarihsel kayıt olarak yazılır.
- Bakım parça tüketimi, iş emri ve bakım kaydıyla bağlanan `out` stock movement üretir. Stok bakiyesi negatif olamaz; bakiyeyi doğrudan düzenleme yoktur.
- Fabrika, bölüm, hat, kategori ve depo ancak devre dışıysa ve hiçbir kayıt kullanmıyorsa kalıcı silinir. Devre dışı tanım yeni kayıtta seçilemez; onu kullanan kayıtlar değişmez.
- Arıza, iş emri, maintenance record ve stock movement geçmişi sessizce silinmez. İptal/kapatma veya dengeleyici hareket kullanılır.

## Durum makineleri
| Nesne | İzin verilen ilerleme | Kurallar |
|---|---|---|
| Arıza | `open → triaged → in_progress → resolved → closed`; `open/triaged → cancelled` | Manager triage/öncelik ve iş emri bağlantısı yapar. Resolver özeti olmadan resolved olmaz. Operator yalnız kendi açık kaydında izinli açıklama günceller; durum/öncelik atayamaz. |
| İş emri | `open → assigned → in_progress → completed`; `open/assigned → cancelled` | atama opsiyonel, ancak başlamadan önce atanmış teknisyen gerekir. Technician yalnız assigned/in_progress işi başlatır ve tamamlar; tamamlanmada `completedAt` + özet zorunlu. Yönetici atama/değişiklik yapar. |
| Bakım planı | `active ↔ paused`; `active/paused → retired` | yalnız Manager/Admin. Tamamlanmış record plan geçmişini korur; nextDueAt plan kuralına göre güncellenir. |
| Stok | hareket kaydı `in`, `out`, `adjustment` | `quantity > 0`; çıkışta yeterli mevcut bakiye transaction içinde okunur. Adjustment yalnız yönetici, gerekçe ile; denge sonrası değeri saklanır. |

## Doğrulamalar ve atomiklik
Gerekli metinler trim edilip boş olamaz; kodlar kendi kapsamlarında benzersiz olmalıdır. Öncelik `low|normal|high|critical`; arıza durumları `open|triaged|in_progress|resolved|closed|cancelled`; iş emri `open|assigned|in_progress|completed|cancelled`. Bitiş tarihi başlangıçtan önce olamaz; süre ve stok negatif olmaz. Client validation kullanıcı deneyimidir, Rules enforcement değildir. Referanslar yazma öncesi doğrulanır; kritik transaction’da mevcut rol, atama ve bakiye yeniden okunur. Bir transaction başarısızsa ne bakiye ne hareket yarım yazılır.

## Yetki ve kapsam
`06-authentication-authorization.md` tek yetki kaynağıdır. UI kontrolü yardımcıdır, Firestore Rules zorunludur. Filtre arayüzü güvenlik sınırı sayılmaz. Rapor/özet yalnız kullanıcının okuyabildiği belge kümesinden üretilir. Uygulama çapında çok fabrika izolasyonu MVP gereksinimi değildir; bu kapsam genişletilirse kurallar/sorgular ayrıca tasarlanmalıdır.
