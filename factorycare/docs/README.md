# FactoryCare — belge dizini

FactoryCare Android uygulamasının işlevsel ve teknik şartnamesi ile Claude Code promptlarının dizinidir. Önce `01-project-overview.md`, sonra görevle ilgili dosyaları okuyun. İzlenebilirliğin ana dosyası `02-functional-requirements.md`’dir.

## Ana şartname
| Dosya | Amaç |
|---|---|
| `01-project-overview.md` | Hedef, kapsam, varsayımlar, kısıtlar |
| `02-functional-requirements.md` | Sabit gereksinimler ve izlenebilirlik matrisi |
| `03-technical-architecture.md` | Flutter/Firebase yapısı ve veri akışı |
| `04-database-design.md` | 15 koleksiyonun alan, CRUD ve indeksler için tek yetkili tanımı |
| `09-testing-strategy.md` | Test planı ve güvenlik/kabul kapsamı |
| `10-development-roadmap.md` | Bağımlılıklara göre 14 günlük plan |
| `11-pdd-workflow.md` | Claude Code görev döngüsü ve prompt kullanımı |
| `12-issue-log.md` | Bildirilen sorunlar: neden, çözüm, doğrulama, önlem |

## Claude Code promptları (`prompts/`)
Dizin: [`prompts/README.md`](../prompts/README.md). Yapım sırası, sistem bağlamı ve prompt → kod → test tablosu oradadır. Kullanılan yapay zekâ Claude Opus 5.6'dır; ilk adımların modelleri de orada yazar.

| Klasör | Amaç |
|---|---|
| `Security/` | Kayıt, oturum, dört rol, erişim matrisi ve Rules gereksinimleri |
| `Modules/` | Her modül için `base.md` (amaç, kurallar, `P-x.y` promptları, `AC-x.y` kriterleri) ve `authz.md` (yetkiler) |
| `Screen/` | 24 ekran, gezinme akışı ve tasarım rehberi |
| `Rules/` | Kayıt, durum geçişi, stok, doğrulama ve test kuralları |

Sunum için demo verisi: `demo-data.md` (promptlar: `prompts/Modules/DemoData/base.md`).

## Kapsam kararı ve varsayımlar
- Metinde doğrudan çelişki vardır: akademik 4.4 fotoğraf/ekler için Firebase Storage isterken açık faturalandırma koşulu Spark uyumluluğu ve MVP’de Storage kullanılmamasını ister. Bu paket, açık no-Blaze MVP koşulunu uygular: Storage kullanılmaz; yalnız arıza fotoğrafları, küçültülerek Firestore’da saklanır (`03`), diğer ekler kapsam dışıdır. Storage gelecekte faturalandırma yeniden incelenirse değerlendirilebilir. Bu, öğretim görevlisine açıklanması gereken akademik gereksinim istisnasıdır.
- Proje belgeleri `docs/`, promptlar `prompts/` klasöründedir; ikisi de `factorycare/` içindedir.
- MVP’de tek fabrika varsayılır; fabrika/bölüm/hat koleksiyonları anlamlı ilişkiler için korunur. Tek Firebase projesi/veritabanı ve dört sabit rol anahtarı kullanılır.
- Ücretsiz kotalar sınırdır; her Firebase hizmetinin sıfır maliyetli olacağını garanti etmez. Proje açılmadan önce resmi plan şartlarını tekrar kontrol edin. Firestore Spark kotaları ve Cloud Storage’ın Blaze koşulu `03-technical-architecture.md` içinde bağlantılıdır.
