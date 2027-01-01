# 1. Proje özeti

## Amaç
FactoryCare, fabrika personelinin makine arızalarını bildirdiği; bakım yöneticisinin iş emirleri, planlar ve ekip atamalarını yönettiği; teknisyenin atanmış işleri tamamlayıp bakım ve parça tüketimini kaydettiği Android uygulamasıdır. Yönetici kullanıcı ve erişim tanımlarını yönetir. MVP, operasyon kayıtlarını Firestore’da merkezileştirir.

## Hedef ve başarı ölçütü
Proje bir kaç haftada, çalışan ve gösterilebilir bir Android akışına ulaşmalıdır: kayıt/giriş → makine ve arıza görünümü → iş emri atama/uygulama → bakım geçmişi → stok hareketi. Ölçütler: dört rolün güvenli sınırları, 15 tanımlı Firestore koleksiyonu, 24 belirgin ekran hedefi, temel sorgular ve yetkisiz işlemlerin reddedilmesi. Uygulamanın test durumu `09-testing-strategy.md` içindedir.

## MVP kapsamı
Kimlik ve profil, rol bazlı gösterge paneli, makine yönetimi, arıza bildirimi/takibi (en fazla 3 küçültülmüş fotoğrafla), iş emri ve teknisyen ataması, bakım planı/kaydı, yedek parça/depo/stok hareketi, kullanıcı/rol yönetimi ve temel operasyon raporları. Bildirimler yalnızca uygulama içindeki durum/başarı geri bildirimi düzeyindedir; bağımsız bildirim altyapısı yoktur.

## Kapsam dışı
Arıza fotoğrafı dışında fotoğraf/dosya ekleme, Firebase Storage, IoT, arıza tahmini, gerçek zamanlı sensörler, ERP, ödeme, gelişmiş analitik, web paneli, çok dil, karmaşık çevrimdışı eşitleme ve zorunlu sunucu işlevleri. Cloud Functions veya başka bir backend eklenmeyecektir.

## Platform ve teknoloji
Flutter/Dart; Firebase Authentication; Cloud Firestore ve Firestore Security Rules; Riverpod; GoRouter; Material 3; Android birincil hedef. Basit feature-first dizin yapısı kullanılır. Kod ve şema adları İngilizce; uygulama ve ana dokümantasyon Türkçedir; Claude Code promptları İngilizcedir.

## Varsayımlar / kararlar
- Tek fabrika için MVP; model çoklu fabrika referanslarını destekler, ancak çok kiracılı kapsam ve kapsamlar arası paylaşım yoktur.
- Dört sabit rol: Admin, Maintenance Manager, Technician, Operator. `roles` ve `permissions` koleksiyonları bunların tanımlı kayıtlarıdır; başka rol eklenmez.
- Akademik 4.4’teki Storage zorunluluğu, aynı metindeki Spark/no-Storage MVP koşuluyla çelişir. MVP’de no-Storage koşulu uygulanır; arıza fotoğrafları Storage yerine Firestore’da saklanır ve bu istisna akademik değerlendirmede açıklanmalıdır.
- Android Firebase yapılandırması proje sahibi tarafından Console’dan sağlanır; dokümantasyon Firebase yapılandırma dosyası üretmez.
