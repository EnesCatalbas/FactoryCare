# FactoryCare — documentation index

Bu paket, bir kaç haftalık Android MVP için Türkçe işlevsel/teknik şartname ve İngilizce Claude Code uygulama promptlarından oluşur. Mevcut Flutter başlangıç projesi `../factorycare/` içindedir; uygulama özelliklerinin tamamlandığı iddia edilmez. Önce `01-project-overview.md`, sonra görevle ilgili az sayıdaki dosyayı okuyun. İzlenebilirlik ana dosyası `02-functional-requirements.md`’dir.

## Ana şartname
| Dosya | Amaç |
|---|---|
| `01-project-overview.md` | Hedef, kapsam, varsayımlar, kısıtlar |
| `02-functional-requirements.md` | Sabit gereksinimler ve izlenebilirlik matrisi |
| `03-technical-architecture.md` | Flutter/Firebase yapısı ve veri akışı |
| `04-database-design.md` | 15 koleksiyonun alan, CRUD ve indeksler için tek yetkili tanımı |
| `05-ui-ux-guidelines.md` | Görsel dil ve ortak ekran durumları |
| `06-authentication-authorization.md` | Dört rol, erişim matrisi, kayıt ve güvenlik kuralları |
| `07-navigation-and-screen-flow.md` | 23 işlevsel hedef ve akış |
| `08-business-rules.md` | Durum geçişleri, stok, geçmiş ve doğrulama kuralları |
| `09-testing-strategy.md` | Test planı ve güvenlik/kabul kapsamı |
| `10-development-roadmap.md` | Bağımlılıklara göre 14 günlük plan |
| `11-pdd-workflow.md` | Claude Code görev döngüsü ve prompt kullanımı |
| `12-issue-log.md` | Bildirilen sorunlar: neden, çözüm, doğrulama, önlem |

## Modül özetleri
`modules/authentication-profile.md`, `dashboard.md`, `machine-management.md`, `fault-management.md`, `work-order-management.md`, `maintenance-management.md`, `inventory-management.md` ve `user-role-management-reporting.md`; amaç, kapsam, izin, akış, doğrulama, kabul, test ve bağımlılıkları tanımlar.

## Sıralı Claude Code promptları
`prompts/01-project-setup.md` ile `13-testing-and-finalization.md` dosyalarını sırayla kullanın; `14-turkish-text-support.md` teslim sonrası düzeltme, `15-demo-data-seeding.md` demo verisi, `16-ui-redesign.md` arayüz yenileme, `17-performance-optimization.md` performans promptudur. Yöntem, prompt şablonu ve prompt → kod → test tablosu `prompts/README.md` içindedir. Her prompt okunacak dosyaları belirtir; Claude’dan mevcut projeyi incelemesini, ilgisiz işlevleri korumasını ve kapsam, güvenlik, test, kabul ile rapor maddelerine uymasını ister.

Sunum için demo verisi: `demo-data.md` (prompt: `prompts/15-demo-data-seeding.md`).

## Kapsam kararı ve varsayımlar
- Metinde doğrudan çelişki vardır: akademik 4.4 fotoğraf/ekler için Firebase Storage isterken açık faturalandırma koşulu Spark uyumluluğu ve MVP’de Storage kullanılmamasını ister. Bu paket, açık no-Blaze MVP koşulunu uygular: ekler MVP dışındadır; Storage gelecekte faturalandırma yeniden incelenirse değerlendirilebilir. Bu, öğretim görevlisine açıklanması gereken akademik gereksinim istisnasıdır.
- `factorycare/` var olan Flutter başlangıç projesidir. Dokümantasyon istenen repo köküne eklenmiştir; uygulama kaynağı değiştirilmemiştir.
- MVP’de tek fabrika varsayılır; fabrika/bölüm/hat koleksiyonları anlamlı ilişkiler için korunur. Tek Firebase projesi/veritabanı ve dört sabit rol anahtarı kullanılır.
- Ücretsiz kotalar sınırdır; her Firebase hizmetinin sıfır maliyetli olacağını garanti etmez. Proje açılmadan önce resmi plan şartlarını tekrar kontrol edin. Firestore Spark kotaları ve Cloud Storage’ın Blaze koşulu `03-technical-architecture.md` içinde bağlantılıdır.
