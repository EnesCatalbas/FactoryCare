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

## P08 uygulama notları
- Akış Rules'ta zorlanır: Admin/Manager `open → assigned` (teknisyen atanınca) ve `open/assigned → cancelled`; `in_progress` ve `completed` yalnız atanan Technician tarafından (`assigned → in_progress`, `in_progress → completed`). `open` iş atanmamış olmalıdır; `assigned/in_progress/completed` teknisyen ister. Tamamlama `completedAt` (sunucu zamanı) ve özet ister. Başlamış iş iptal edilemez/yeniden atanamaz. Silme yoktur.
- Yönetici güncellemesi yalnız planlama alanlarını (`title, priority, status, assignedTechnicianId, dueAt, description`) değiştirebilir; yürütme alanlarına (`startedAt/completedAt/completionSummary`) dokunamaz. Teknisyen planlama alanlarını değiştiremez.
- Atama: yalnız aktif Technician (create ve atama değişiminde Rules + repository kontrolü). Sonradan devre dışı kalan teknisyen, yöneticinin işi iptal etmesini engellemez; ekranda uyarı gösterilir. Başlamış işte teknisyen değiştirilemez (bilinen sınır).
- Eşzamanlılık: yazmalar transaction içinde mevcut durumu yeniden okur; beklenen durum değişmişse işlem reddedilir ve güncel hali yüklenir (sessiz üzerine yazma yok).
- Arızadan oluşturma: `/work-orders/new?faultId=` — makine/öncelik/başlık/açıklama arızadan doldurulur, makine kodu snapshot'ı iş emrine yazılır, `sourceFaultReportId` bağlanır. Aynı arıza için iş emri varsa mevcutlar gösterilir ve “Yine de yeni iş emri aç” onayı istenir. Arıza durumu otomatik değişmez (yönetici triage ekranından günceller).
- Operator, kendi arızasının detayında bağlı iş emirlerinin yalnız sınırlı özetini görür (başlık, durum, tamamlama özeti; teknisyen yok). İş emri detay ekranına erişemez.
- Technician listesi `assignedTechnicianId == uid` ile sınırlıdır. Teknisyenin bağlı arızayı doğrudan okuması hâlâ yoktur; bağlam iş emrinin başlık/açıklama alanındadır.
- Bakım kaydı ve parça tüketimi bağlantıları P09/P10'da eklenecektir (şu an uygulanmış değildir).
