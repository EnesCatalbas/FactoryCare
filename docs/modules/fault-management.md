# Arıza yönetimi modülü

## Amaç ve kapsam
Üretim operatörünün makine arızasını kaydedip durumunu izlemesini, Manager’ın öncelik ve triage yönetmesini sağlar. Arıza listesi, oluşturma, detay ve iş emrine bağlanma kapsamda; attachment, fotoğraf ve makine sensör alarmı yoktur.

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
