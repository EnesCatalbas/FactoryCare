# Durum kuralları

Kendi promptu yoktur; modül ve ekran promptlarına bağlam olarak eklenir.

## Durum makineleri
| Nesne | İzin verilen ilerleme | Kurallar |
|---|---|---|
| Arıza | `open → triaged → in_progress → resolved → closed`; `open/triaged → cancelled` | Manager triage/öncelik ve iş emri bağlantısı yapar. Resolver özeti olmadan resolved olmaz. Operator yalnız kendi açık kaydında izinli açıklama günceller; durum/öncelik atayamaz. |
| İş emri | `open → assigned → in_progress → completed`; `open/assigned → cancelled` | atama opsiyonel, ancak başlamadan önce atanmış teknisyen gerekir. Technician yalnız assigned/in_progress işi başlatır ve tamamlar; tamamlanmada `completedAt` + özet zorunlu. Yönetici atama/değişiklik yapar. |
| Bakım planı | `active ↔ paused`; `active/paused → retired` | yalnız Manager/Admin. Tamamlanmış record plan geçmişini korur; nextDueAt plan kuralına göre güncellenir. |
| Stok | hareket kaydı `in`, `out`, `adjustment` | `quantity > 0`; çıkışta yeterli mevcut bakiye transaction içinde okunur. Adjustment yalnız yönetici, gerekçe ile; denge sonrası değeri saklanır. |
