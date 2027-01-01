# 6. Kimlik doğrulama ve yetkilendirme

## Dört rol (tam liste)
| Rol | İzin özeti |
|---|---|
| Admin | Tüm modüller/kayıtlar; kullanıcı ve rol/izin yönetimi; operasyonel kayıt yönetimi. |
| Maintenance Manager | Arıza, iş emri, teknisyen ataması, bakım planı/kaydı, makine ve stok işlemleri, operasyon raporları. Kullanıcı rolü/permission tanımı yönetemez. |
| Technician | Yalnız atanmış iş emirleri ve ilgili makine/arıza bilgisi; izinli durum/not güncelleme; tamamlanmış bakım ve parça tüketimi kaydı. Kullanıcı/rol yönetemez. |
| Operator | Açık kayıt, kendi profilini güncelleme, yetkili makine bilgisini okuma, arıza açma ve yalnız kendi arızalarını izleme. Başka kullanıcı/operasyon yönetimi yok. |

## Kayıt ve profil
Firebase Auth e-posta/şifre kullanır. Public registration açıktır; Auth UID ile aynı ID’deki `users` belge oluşturulurken Rules sadece `roleId == operator`, `status == active` ve sahibin UID’sini kabul eder. İstemciden gönderilen Admin/Manager/Technician rolü reddedilir. Kullanıcı kendi `roleId`, `status`, `departmentId`, `factoryId` alanlarını değiştiremez. Parola sıfırlama Auth üzerinden; hata mesajları kullanıcıya güvenli ve genel olmalıdır.

Oturumu açık kalmış kullanıcı uygulamayı açtığında, cihazdaki profil kopyası geçerli rol ve `active` durumundaysa arayüz onunla açılır. Sunucudaki profil aynı anda okunur: devre dışı, eksik veya reddedilen profil oturumu kapatır, değişen rol hemen uygulanır; bağlantı yoksa kopya geçerli kalır. Yeni girişte her zaman sunucu beklenir. Bu yalnız arayüz hızıdır; Rules kopyayı kullanmaz, her okuma ve yazmada sunucudaki rolü denetler.

## Erişim matrisi
| Kaynak/işlem | Admin | Manager | Technician | Operator |
|---|---|---|---|---|
| `users` | read, düzenleme, rol atama ve deaktivasyon; silme yok | sınırlı teknisyen listeleme/atama için read; rol/profile yönetimi yok | kendi profil read/update izinli alanlar | kendi profil read/update izinli alanlar |
| `roles` | oluştur/düzenle; silme yok | read | read | read |
| `permissions` | oluştur/düzenle; silme yok | erişim yok | erişim yok | erişim yok |
| Fabrika, bölüm, hat, kategori, depo | oluştur/düzenle/deactivate; devre dışı ve kullanılmayanı sil | oluştur/düzenle/deactivate | read | read (depo hariç) |
| Makine, parça | oluştur/düzenle/deactivate | oluştur/düzenle/deactivate | read | makine read |
| `fault_reports` | tüm CRUD/iş akışı | tüm operasyon CRUD/iş akışı | read yok; atanan iş emrindeki bilgi ve arıza fotoğrafları | create, own read, sınırlı own update |
| `fault_reports/photos` | read; kendi açık arızasına create | read; kendi açık arızasına create | bağlı iş emri kendisine atanmışsa read | own read; kendi açık arızasına create |
| `work_orders`,`maintenance_plans` | tüm | tüm | assigned work read ve dar update | kendi arızası ile bağlantılı sınırlı iş özeti read |
| `maintenance_records`,`stock_movements` | tüm read; kayıt/stoğu yönetir | tüm read; bakım/stoğu yönetir | assigned work ile create; ilgili read; update/delete yok | read yok |
| `dashboard`,`reporting` | tüm kapsam | operasyon kapsamı | kendi atamaları | kendi arızaları ve genel makine bilgisi |

## Firestore Rules gereksinimleri
1. Varsayılan ret; Auth zorunlu. Her write’da `request.auth.uid`, belge sahibi ve `users/{uid}` aktif rol kontrolü.
2. User create yalnız Auth sahibi UID ve izinli alanlar/Operator sabiti; self-update alan listesiyle sınırlı; rol güncellemesi Admin-only.
3. Work order read/update koşulu `assignedTechnicianId == request.auth.uid`; update’te yalnız izinli durum, started/completed zaman ve iş özeti alanları değişebilir; atama/makine/öncelik değişemez.
4. Operator arıza read sorgusu owner alanına (`reporterId`) göre kısıtlanmalı; yalnız kendi belgelerine query. Rules filtre değildir: sorgu tüm kayıtları kapsayabilecekse reddedilir.
5. Operasyonel enum, zorunlu alan ve immutable alanlar create/update bazında doğrulanır. Bakım/stok geçmişinde update/delete kapalı veya alan bazında daraltılır.
6. Rules belge başına sınırlı `get` ile rol kontrolü yapar; Firestore Rules koleksiyon sorgusu yapamaz. Bu nedenle `roles/permissions` dokümanını değiştirmek tek başına yetki yükseltmez; gerçek erişim matrisi Rules’ta sabit ve denetlenebilir kalır.

## İlk Admin ve riskler
İlk Admin, yalnız güvenilir Firebase Console/kurumsal yönetim süreciyle sağlanır: doğrulanmış Auth hesabı oluştur, `users/{uid}` rolünü güvenli yönetici oturumuyla `admin` olarak kur, sonra Rules etkinliğini ve erişimi doğrula. Public client yolundan bootstrap yoktur. Yönetici hesabı paylaşılmaz. Firestore Rules Admin SDK çağrılarını korumaz; bu MVP’de Admin SDK kullanan sunucu yoktur. Kullanıcı devre dışı bırakma ve Auth hesabını kapatma tek istemci write’ı gibi düşünülmez; operasyon kontrollü yönetim adımıdır.
