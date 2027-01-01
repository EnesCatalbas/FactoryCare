# 7. Gezinme ve ekran akışı

Aşağıdaki 24 satır ayrı tanımlı route/destinasyondur. Formlar ve kartlar ortak widget kullanabilir. Kısaltmalar: **Y/B/H** = yükleniyor / boş / hata; hepsi Türkçe metin, tekrar dene (uygunsa) ve başarılı kayıt geri bildirimi içerir. Erişim, 06’daki Rules politikasıyla eşleşir.

| # / ekran | Amaç; rol | UI ve eylemler | Veri; sonraki hedef | Durum |
|---|---|---|---|---|
| 1 Splash | Oturum açılışını çöz; herkes | logo, progress; auth state bekle | Auth, users → 2, 5 veya hata | Y: kısa; B: profil yoksa güvenli çıkış/kayıt; H: tekrar dene |
| 2 Login | Oturum; herkes | e-posta/şifre, giriş, kayıt/parola linki | Auth/users → 5,3,4 | Y: düğme kilitli; B: yok; H: kimlik bilgisi mesajı |
| 3 Register | Operator kayıt; herkes | ad/e-posta/şifre/tekrar, kayıt | Auth + users → 5/2 | Y: submit; B: ilk form; H: alan/hesap hatası |
| 4 Forgot Password | Sıfırlama; herkes | e-posta, gönder | Auth → 2 | Y: gönderiliyor; B: form; H: genel hata |
| 5 Dashboard | Operasyon özeti; girişli, role filtreli | role göre kısayol, öncelikli ve genel metrik kartları, son kayıt | operasyon koleksiyonları → list/detail | Y: kart placeholders; B: sıfır durum; H: yeniden yükle |
| 6 User Profile | Kendi profil; girişli | ad/iletişim, kaydet, çıkış | users/Auth → 5/23 | Y: profile load; B: profil eksik; H: yükle/kaydet hatası |
| 7 User Management | Kullanıcı yönet; Admin; Manager sadece atama için sınırlı seçim | arama, filtre, aktif rozeti, kullanıcı aç | users → 8/17 | Y: liste; B: eşleşme yok; H: Rules/query hatası |
| 8 User Detail/Edit | Profil/rol/deaktivasyon; Admin | kullanıcı alanları, rol seçimi, confirm | users,roles → 7 | Y: detay; B: bulunamadı; H: yetki/validation |
| 9 Role & Permission | Dört rol kataloğu; Admin | rol ve permission listesi, açıklama düzenle | roles,permissions → 23 | Y: liste; B: seed eksik; H: read/write hatası |
| 10 Machine List | Makine bul; tüm girişli, kapsam | arama, fabrika/hat/durum filtresi | machines,lines,categories → 11/12 | Y: liste; B: kayıt yok; H: query/izin |
| 11 Machine Detail | Makine ve ilişkili işler; tüm uygun rol | durum/konum kartı, arıza/geçmiş tabı | machines,faults,work,maintenance → 15/17/19 | Y: detay; B: ilgili geçmiş boş; H: yükleme |
| 12 Machine Create/Edit | Varlık düzenle; Admin/Manager | doğrulamalı alanlar, hat/kategori seçim, aktiflik | machines,lines,categories → 11/10 | Y: save; B: form; H: alan/unique/permission |
| 13 Fault Report List | Arızaları izle; Admin/Manager tüm, Operator own; Tech yalnız açıklama görür | filtre, durum/öncelik, yeni bildirim; teknisyen menüsünde yer almaz (arızaları iş emrinden izler) | fault_reports,machines → 14/15 | Y: liste; B: role göre boş; H: query/izin |
| 14 Fault Report Create | Arıza bildir; Operator, Manager | makine seç, başlık/açıklama/öncelik, isteğe bağlı fotoğraf, gönder | fault_reports,machines → 15 | Y: submit; B: form; H: makine/Rules/network |
| 15 Fault Report Detail | Durum ve iş bağlantısı; ilgili roller | açıklama, fotoğraflar, durum geçmiş özeti, iş emri aksiyonu | fault_reports,work_orders → 17 | Y: read; B: yok/erişim kapsamı; H: yetki |
| 16 Work Order List | İşleri yönet; Admin/Manager all, Tech assigned | filtre, atama/durum, yeni iş | work_orders,users,machines → 17 | Y: liste; B: filtreye uygun yok; H: query |
| 17 Work Order Detail | İşi yürüt; yönetici veya atanan teknisyen | iş özeti, kaynak arızanın fotoğrafları, durum eylemleri, bakım/parça bağlantısı | work_orders,users,machines,faults → 19/21/15 | Y: detay; B: yok; H: atama/Rules |
| 18 Maintenance Plan | Planlı bakımı yönet; Admin/Manager, ilgili Tech read | plan listesi, tarih/aktiflik, düzenle | maintenance_plans,machines → 11/19 | Y: liste; B: plan yok; H: tarih/izin |
| 19 Maintenance Record | Tamamlanmayı kaydet; Manager/assigned Tech | özet, süre, kullanılan parça, tamamla | maintenance_records,work_orders,stock_movements → 17/11 | Y: save; B: ilişki yok; H: stok/transaction |
| 20 Spare Parts & Inventory | Parça/bakiye; Admin/Manager edit, Tech read | arama, bakiye/eşik, parça düzenle | spare_parts,warehouses → 21 | Y: liste; B: parça yok; H: query |
| 21 Stock Movement | Giriş/tüketim; Manager/Admin veya assigned Tech consumption | parça/depo/miktar/tür, onay ve bakiye | stock_movements,spare_parts,work_orders → 20/17 | Y: transaction; B: kayıt yok; H: eksi stok/race/izin |
| 22 Reporting | Operasyon özeti; Admin/Manager; Tech kendi iş özeti; Operator kendi arızaları | tarih/durum filtresi, sayı/listeler | fault/work/plan/maintenance/machine → 11/15/17/19 | Y: özet; B: aralık boş; H: query/limit |
| 23 Settings | Profil ve app tercihleri; girişli | hesap, uygulama bilgisi, çıkış | users/Auth → 6/2 | Y: profil; B: değer yok; H: güvenli mesaj |
| 24 Definitions | Tanımları yönet; Admin/Manager, silme yalnız Admin | tür seçimi, yeni/düzenle, devre dışı bırak/etkinleştir, onaylı kalıcı silme | factories,departments,production_lines,machine_categories,warehouses | Y: liste; B: kayıt yok; H: kullanılan kayıt silinmez, neden gösterilir |

## Ana akışlar
Kayıtsız → Login/Register/Forgot → Splash çözümleme → Dashboard. Operator: makine → arıza oluştur → kendi arızası/durum. Manager: arıza → iş emri aç/teknisyen ata → bakım planı veya tamamlanma izle → rapor. Technician: atanmış iş → başlat → parça tüketimi → bakım kaydı → tamamla. Admin: kullanıcı/rol ve referans verileri → tüm operasyon. Deep link veya route parametresi ile açılan kayıt, route guard’dan sonra belge Rules ile tekrar denetlenir.
