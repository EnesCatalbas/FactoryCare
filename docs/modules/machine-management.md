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
