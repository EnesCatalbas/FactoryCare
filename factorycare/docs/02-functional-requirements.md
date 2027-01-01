# 2. İşlevsel gereksinimler ve izlenebilirlik

Gereksinim kodları modüller ve testlerde sabittir. Ayrıntılı alanlar `04`, yetki `prompts/Security/`, ekranlar `prompts/Screen/`, kurallar `prompts/Rules/` içindedir.

| ID | Gereksinim | Modül / ekran | Koleksiyon | Prompt | Test |
|---|---|---|---|---|---|
| FR-AUTH-001 | E-posta/şifre ile giriş, çıkış, kayıt ve parola sıfırlama | Auth; 1–4 | users (Auth kimliği) | P-3 | TEST-AUTH-01/02 |
| FR-AUTH-002 | Her açık kayıt Operator olur; kendi rolünü değiştiremez | Auth; 3,6 | users, roles | P-3 | TEST-SEC-01/02 |
| FR-DASH-001 | Yetkiye göre operasyon sayaçları ve kısayollar | Dashboard; 5 | machines, fault_reports, work_orders, maintenance_plans, maintenance_records | P-5 | TEST-DASH-01 |
| FR-MACHINE-001 | Admin/yönetici makine tanımlar; yetkili kullanıcılar okur | Machines; 10–12 | machines, production_lines, machine_categories | P-6 | TEST-MACHINE-01 |
| FR-MACHINE-002 | Admin/yönetici tanımları (fabrika, bölüm, hat, kategori, depo) düzenler; Admin kullanılmayanı kalıcı siler | Machines; 24 | factories, departments, production_lines, machine_categories, warehouses | P-6 | TEST-DEF-01 |
| FR-FAULT-001 | Operatör makineye arıza bildirir ve kendi bildirimini izler | Faults; 13–15 | fault_reports, machines | P-7 | TEST-FAULT-01/02 |
| FR-FAULT-002 | Arızayı bildiren en fazla 3 fotoğraf ekler; yetkili roller ve atanan teknisyen görür | Faults, Work orders; 14, 15, 17 | fault_reports/photos, work_orders | P-18 | TEST-PHOTO-01 |
| FR-WORK-001 | Yönetici arızadan iş emri açar, atar ve durumunu yönetir | Work orders; 16–17 | work_orders, fault_reports, users, machines | P-8 | TEST-WORK-01/02 |
| FR-MAINT-001 | Planlı/bildirime dayalı bakım tamamlanır ve geçmiş saklanır | Maintenance; 18–19 | maintenance_plans, maintenance_records, work_orders | P-9 | TEST-MAINT-01 |
| FR-INV-001 | Parça ve depo miktarı hareket kayıtlarıyla değişir; eksi stok olmaz | Inventory; 20–21 | spare_parts, warehouses, stock_movements | P-10 | TEST-INV-01/02 |
| FR-ADMIN-001 | Admin kullanıcı ve dört rol tanımını yönetir | Users/roles; 7–9 | users, roles, permissions | P-11 | TEST-ADMIN-01/02 |
| FR-REPORT-001 | Operasyon listeleri ve özet raporları filtrelenir | Reporting; 22 | beş operasyon koleksiyonu | P-12 | TEST-REPORT-01 |
| NFR-SEC-001 | Bütün istemci erişimleri Firestore Rules ile sınırlandırılır | Tüm modüller | users + ilgili koleksiyonlar | P-2, P-13 | TEST-SEC-03/04 |
| NFR-DATA-001 | Geçmiş operasyon kayıtları silinmez; sorgular indekslenir | Core; tüm liste ekranları | İlgili koleksiyonlar | P-4, P-13 | TEST-DATA-01 |

## Ekran izlenebilirliği
| UI ID | Hedef | Koleksiyon | Prompt | Test |
|---|---|---|---|---|
| UI-01 | Splash | users | P-3 | TEST-AUTH-02 |
| UI-02 | Login | users/Auth | P-3 | TEST-AUTH-01 |
| UI-03 | Register | users/Auth | P-3 | TEST-AUTH-02, TEST-SEC-01 |
| UI-04 | Forgot Password | Auth | P-3 | TEST-AUTH-01 |
| UI-05 | Dashboard | machines, fault_reports, work_orders, maintenance_plans, maintenance_records | P-5 | TEST-DASH-01 |
| UI-06 | User Profile | users | P-3 | TEST-AUTH-01, TEST-SEC-02 |
| UI-07 | User Management | users | P-11 | TEST-ADMIN-01 |
| UI-08 | User Detail/Edit | users, roles | P-11 | TEST-ADMIN-01/02 |
| UI-09 | Role and Permission | roles, permissions | P-11 | TEST-ADMIN-02 |
| UI-10 | Machine List | machines, production_lines | P-6 | TEST-MACHINE-01 |
| UI-11 | Machine Detail | machines, fault_reports, work_orders, maintenance_records | P-6 | TEST-MACHINE-01 |
| UI-12 | Machine Create/Edit | machines, machine_categories, production_lines | P-6 | TEST-MACHINE-01 |
| UI-13 | Fault Report List | fault_reports | P-7 | TEST-FAULT-01/02 |
| UI-14 | Fault Report Create | fault_reports (+photos), machines | P-7 | TEST-FAULT-01, TEST-PHOTO-01 |
| UI-15 | Fault Report Detail | fault_reports (+photos), work_orders | P-7/P-8 | TEST-FAULT-02, TEST-PHOTO-01 |
| UI-16 | Work Order List | work_orders | P-8 | TEST-WORK-01 |
| UI-17 | Work Order Detail | work_orders, users, machines, fault_reports/photos | P-8 | TEST-WORK-01/02, TEST-PHOTO-01 |
| UI-18 | Maintenance Plan | maintenance_plans | P-9 | TEST-MAINT-01 |
| UI-19 | Maintenance Record | maintenance_records, work_orders, stock_movements | P-9/P-10 | TEST-MAINT-01 |
| UI-20 | Spare Parts and Inventory | spare_parts, warehouses | P-10 | TEST-INV-01 |
| UI-21 | Stock Movement | stock_movements, spare_parts, work_orders | P-10 | TEST-INV-01/02 |
| UI-22 | Reporting | machines, fault_reports, work_orders, maintenance_plans, maintenance_records | P-12 | TEST-REPORT-01 |
| UI-23 | Settings | users/Auth | P-3/P-4 | TEST-AUTH-01 |
| UI-24 | Definitions | factories, departments, production_lines, machine_categories, warehouses | P-6 | TEST-DEF-01 |

## Rol başına CRUD özeti
| Veri | Create | Read | Update | Delete/deactivate |
|---|---|---|---|---|
| Profil | Her kullanıcı kendi Operator kaydı | Kendi profil; Admin kullanıcı listesi | Kişi kendi profilin izinli alanları; Admin kullanıcı alanları/rol | Admin devre dışı bırakır; Auth hesabı güvenli süreçle kapatılır |
| Fabrika/bölüm/hat/kategori/depo | Admin, Maintenance Manager | Giriş yapmış kullanıcı; depo Operator’a kapalı | Admin/Manager | Admin/Manager deaktive eder; Admin devre dışı ve kullanılmayan kaydı kalıcı siler |
| Makine/parça | Admin, Maintenance Manager | Giriş yapmış kullanıcı; parça Operator’a kapalı | Admin/Manager; stok miktarı yalnız hareket | Deaktive edilir; silme yok |
| Arıza | Operator, Admin/Manager | Operator kendi; Admin/Manager tümü; Technician okuyamaz, bilgiyi iş emrinden görür | Operator yalnız kendi açık kaydının açıklaması; Admin/Manager durum/öncelik | Fiziksel silme yok; Admin/Manager kapatır/iptal eder |
| Arıza fotoğrafı | Arızayı bildiren, arıza `open` iken | Bildiren; Admin/Manager; bağlı iş emrine atanan Technician | Değişmez | Silme yok |
| İş emri/plan | Admin/Manager | Admin/Manager; Technician yalnız atanmış iş ve bütün planlar; Operator yalnız kendi arızasına bağlı iş özeti | Admin/Manager; Technician sadece atanmış işin izinli durum ve iş notu | Fiziksel silme yok; iptal/arsivleme |
| Bakım kaydı/stok hareketi | Technician atanmış iş bağlamında / Manager; stok hareketi yetkili Manager/Technician tüketim akışı | İş rolü/kapsamı | Hareket değişmez, düzeltme yeni harekettir; bakım kaydında yalnız Admin/Manager özeti düzeltir | Silme yok |
| Roller/izinler | Sabit dört seed; Admin düzenler | Roller: aktif kullanıcılar; izinler: yalnız Admin | Admin | Sabit kayıtlar silinmez |

## Kabul sınırı
Bu paket spesifikasyondur. Uygulama kabulü, ilgili ekran akışlarının gerçek Auth/Firestore verisiyle çalışması ve negatif yetki testlerinin geçmesiyle yapılır; son veri kaynağı mock olamaz. Storage maddesi kapsam çatışması nedeniyle açık akademik istisnadır (`README.md`).
