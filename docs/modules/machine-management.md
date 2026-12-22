# Makine yönetimi modülü

## Amaç ve kapsam
Makine kayıtlarını fabrika, üretim hattı ve kategori ile ilişkilendirip arıza/bakım bağlamında göstermektir. Liste, detay, create/edit ve soft deactivation kapsamda. Bakım/arıza makine geçmişi detayda gösterilir; IoT ve fotoğraf yoktur.

## Koleksiyonlar / ekranlar
`factories`, `departments`, `production_lines`, `machine_categories`, `machines`; ekranlar 10 Makine Listesi, 11 Detay, 12 Create/Edit.

## Roller ve akış
Admin/Manager fabrika, hat, kategori ve makine referanslarını kurar ve makineyi ekleyip düzenler. Tüm girişli roller yalnız yetkili makine bilgisini okur; Technician atanmış iş bağlamında detaya gider. Formda var olan hat ve kategori seçilir, kayıt sonrası detay veya filtreli liste açılır. İlgili arıza/work/maintenance referansı varsa makine fiziksel silinmez.

## Kurallar / doğrulama
Makine bir mevcut üretim hattına, üretim hattı mevcut fabrikaya ve kategoriye bağlıdır. Kod benzersiz, ad/kod zorunlu, status tanımlı enum, opsiyonel devreye alma tarihi geçerli olmalı. Arama/filter sorguları sınırlı ve indeksli; görüntülenen snapshot ID’nin yerine geçmez.

## Hatalar
Eksik katalog, artık mevcut olmayan referans, duplicate code, permission-denied ve ağ hatası alan/form düzeyinde gösterilir. Başarısız güncellemede eski değer gösterilmeye devam eder ama başarı bildirimi çıkmaz.

## Kabul ve test
FR-MACHINE-001; rol bazlı create/update/read, hat/kategori referans validasyonu, arama/filtre, boş/hata state. TEST-MACHINE-01 ve TEST-DATA-01. Prompt P06.

## Bağımlılıklar
P02/P04 Auth ve ortak Firestore yapısı; P07 arıza bildirimi ve P09 bakım makine kaydı seçimine bağlıdır.

## P06 uygulama notları
- Durum değerleri: `operational` (Çalışıyor), `under_maintenance` (Bakımda), `out_of_service` (Hizmet dışı), `inactive` (Devre dışı). Makine silinmez; “Devre dışı bırak” durumu `inactive` yapar, “Yeniden etkinleştir” `operational` yapar. Firestore Rules enum'u zorlar.
- Kod benzersizliği Rules ile doğrulanamaz; repository yazmadan önce `code` sorgusu yapar (büyük harfe normalize). Eşzamanlı iki yazımda yarış penceresi kalır (bilinen sınır).
- Liste: ad sırasına göre sayfalı (20), hat/durum filtreli; arama kod veya ad **başlangıcı** ile sınırlı sorgudur (alt dizi araması yoktur).
- Rota koruması: `/machines/new` ve `/machines/:id/edit` yalnız Admin/Manager; asıl yetki Rules'tadır.
- Referans veri (fabrika, bölüm, hat, kategori) makine formundan satır içi eklenebilir; düzenleme/devre dışı bırakma ekranı bu fazda yoktur.
- Detaydaki geçmiş bağlantıları (`/faults?machineId=`, `/work-orders?machineId=`, `/maintenance-plans?machineId=`, `/reports?...`) hedef modüller (P07+) gelene kadar yer tutucu ekranlara gider; filtreyi o fazlar uygular.
