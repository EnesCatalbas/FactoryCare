# Arıza yönetimi modülü

## Amaç ve kapsam
Üretim operatörünün makine arızasını kaydedip durumunu izlemesini, Manager’ın öncelik ve triage yönetmesini sağlar. Arıza listesi, oluşturma, detay ve iş emrine bağlanma kapsamda; en fazla 3 fotoğraf eklenebilir. Başka dosya türü ve makine sensör alarmı yoktur.

## Koleksiyonlar / ekranlar
`fault_reports`, `machines`, `users`, `work_orders`; ekranlar 13 Arıza Listesi, 14 Create, 15 Detail.

## Roller ve akış
Operator makine seçip başlık, açıklama, öncelik girerek rapor oluşturur; yalnız kendi raporlarını okur ve takip eder. Manager/Admin tüm kayıtları görür, triage/öncelik/durum düzenler, uygun kayıttan work order açar. Technician yalnız atanmış işin bağlı arızasını okur. Oluşturucu ID Auth UID’den alınır.

## Kurallar / doğrulama
Var olan makine; boş olmayan başlık/açıklama; `low|normal|high|critical`; `open|triaged|in_progress|resolved|closed|cancelled`. Operator status veya owner atayamaz. Çözüm özeti olmadan resolved/closed akışı tamamlanmaz. Silme yerine durumla kapatılır.

## Hatalar
Makine artık aktif değil, Rules reddi, network timeout, aynı anda Manager güncellemesi veya iş emri açma hatası. Kullanıcıya duplicate submit önlenir; başarısız bağlantı “oluşturuldu” göstermez.

## Kabul ve test
FR-FAULT-001; Operator create/own read, another user’s report read denied, Manager all/status/work conversion. TEST-FAULT-01/02, TEST-SEC-02/04. Prompt P07.

## Bağımlılıklar
Auth/Rules P03, routing/repository P04, machine references P06; work order conversion P08.

## P07 uygulama notları
- Durum akışı Rules'ta zorlanır: `open → triaged | cancelled`, `triaged → in_progress | cancelled`, `in_progress → resolved`, `resolved → closed`; `closed`/`cancelled` terminaldir. `resolved` ve `closed` için `resolutionSummary`, `closed` için `closedAt` zorunludur.
- Devre dışı (`inactive`) makine için yeni arıza oluşturulamaz (Rules + repository kontrolü; formda yalnız aktif makineler listelenir, ilk 100 makine).
- Oluşturma: `reporterId` Auth UID'den, `status` her zaman `open`, makine kod/ad snapshot'ı kayda yazılır; çift gönderim engellenir.
- Liste: Operator yalnız `reporterId == uid` sorgusu yapar; Admin/Manager tümünü görür; filtreler durum (`active` = açık/değerlendirilen/işlemde), öncelik ve `machineId` (sorgu parametresi). Sayfalı (20), `reportedAt` azalan.
- **Bilinen sınır:** Technician `fault_reports` okuyamaz (Rules'ta iş emrinden arızaya ters arama ifade edilemez); arıza listesi teknisyen için açıklama gösterir. Teknisyen işi, iş emri ve fotoğraflar üzerinden izler.
- “İş emri oluştur” düğmesi `/work-orders/new?faultId=<id>` adresine gider (P08'de uygulandı); arıza detayı bağlı iş emirlerini listeler.
- Operatörün kendi açık kaydının açıklamasını düzenlemesi Rules'ta izinlidir ancak P07 arayüzünde sunulmaz.

## Fotoğraflar (FR-FAULT-002)
- Yöntem ve kota `03`, alanlar `04`, yetki `06` dosyasındadır.
- Fotoğraf yalnız arıza bildirirken seçilir; gönderilen fotoğraf değiştirilemez ve silinemez. Ulaşmayan fotoğrafı bildiren, arıza `open` iken yeniden seçebilir.
- İş emri arızadan açılırken fotoğraflar o işin teknisyenine açılır; iş başka teknisyene atanırsa erişim de ona geçer. Aynı arızadan ikinci iş emri açılırsa fotoğrafları yalnız son işin teknisyeni görür.
- TEST-PHOTO-01. Prompt P18.
