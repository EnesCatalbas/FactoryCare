# İş emri yönetimi modülü

## Amaç ve kapsam
Arıza veya planlı ihtiyaca yönelik işi oluşturup teknisyene atamak, durumunu ve tamamlanma özetini izlemek. İş listesi/detayı, atama, kontrollü durum akışı kapsamda; SLA, onay zinciri ve otomatik dispatch yoktur.

## Koleksiyonlar / ekranlar
`work_orders`, `fault_reports`, `machines`, `users`; ekran 16 Work Order List, 17 Detail, kaynak bağlamları 15 ve 19.

## Yetki / iş akışı
Admin/Manager iş açar, makine/kaynak arızayı bağlar, aktif Technician atar ve öncelik/tarih düzenler. Technician yalnız atandığı işi okur; başlatır, izinli notları girer ve özetle tamamlar. Operator yalnız kendi arızasıyla bağlantılı sınırlı durum özeti görebilir. Completion, timestamp ve özetsiz yapılamaz.

## İş kuralları / validation
İzinli durumlar `open → assigned → in_progress → completed`; `open/assigned → cancelled`. Atanan iş olmadan Technician başlayamaz. Atama/makine/priority gibi yönetici alanlarını Technician değiştiremez. Makine ve opsiyonel kaynak arıza mevcuttur; due date mantıklıdır.

## Hatalar
Atanan teknisyen devre dışı, eski makine, çakışan status, Rules reddi veya ağ kesilmesi. İş emri create işleminin iki kez gönderilmesi engellenir; istemciden idempotency garantisi yoksa duplicate UI aksiyonu disable edilir.

## Kabul ve test
FR-WORK-001: Manager atar, technician sınırlandırılmış update yapar, tarih/özet ve status geçerli. TEST-WORK-01/02, TEST-SEC-03. Prompt P08.

## Bağımlılıklar
Auth/security P03, architecture P04, machine/fault P06–07; P09 maintenance record ve P10 stok tüketimi iş emrine bağlanır.
