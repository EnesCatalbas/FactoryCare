# 7, 18 – Arıza yönetimi modülü

Yetkiler: authz.md. Ekranlar: FaultScreen.md.

**Amaç:** Makine arızasını kaydetmek, durumunu izlemek ve arızaya en fazla 3 fotoğraf eklemek.

**Bağlam:** P-6 makineler, P-1.2 hata türleri, P-17.1 kopya kalıbı. P-18 promptları iş emri modülünden (P-8) sonra verilir;
fotoğraf yöntemi ve kotası docs/03-technical-architecture.md içindedir.

## Promptlar

### P-7.1 – Arıza modeli ve doğrulama
```text
lib/features/faults/models/fault_report.dart: FaultPriority (low, normal, high, critical; Düşük, Normal, Yüksek,
Kritik), FaultStatus (open, triaged, in_progress, resolved, closed, cancelled; next, isTerminal, isActive,
needsSummary, activeValues), FaultReport (tryParse, machineLabel "Ad (KOD)"), photoCountOf (1–3, yoksa 0),
FaultInput, FaultTriage, FaultFilters (fromQuery: status=active → activeOnly; bilinmeyen değer yok sayılır; copyWith).
lib/features/faults/data/fault_validation.dart: başlık 3–120, açıklama 10–2000, makine zorunlu, çözüm özeti 1–2000.
```

### P-7.2 – Arıza repository
```text
lib/features/faults/data/fault_repository.dart: FaultScope (ownOnly = Operator, canList = Technician değil, isStaff),
FaultPage, FaultRepository, FirestoreFaultRepository.
- list: Operator'de her zaman reporterId == uid; machineId, status (veya activeValues whereIn), priority filtreleri;
  reportedAt azalan; 20'lik sayfa.
- create: doğrula; makineyi sunucudan oku, yoksa veya inactive ise alan hatası ("Bu makine devre dışı; arıza
  bildirilemez."); status open, makine kod/ad kopyası,
  photoCount yalnız >0 ise, reportedAt/createdAt/updatedAt sunucu zamanı. Kayıt kimliği döner.
- triage: güncel kaydı okur; izinli olmayan geçişi ve terminal kaydı reddeder; resolved/closed için özet ister;
  closed'da closedAt sunucu zamanı; önceliği değiştirebilir.
```

### P-7.3 – Sağlayıcılar
```text
lib/features/faults/providers/fault_providers.dart: repository (sunucu/yerel), faultScope, faultDetail/localFault(id),
faultMachineOptions (ilk 100 makineden aktif olanlar, 5 dakika bellekte; iş emri ve bakım formları da kullanacak),
FaultListState ve FaultListController (start, setFilters, refresh, loadMore; P-17.1 kalıbı; kapsam değişince aynı
filtreyle yeniden yükler; Technician'da sorgu çalıştırmaz).
```

### P-18.1 – Android'de küçültme
```text
MainActivity.kt: MethodChannel "factorycare/photo", yöntem "shrink"(path, maxSide, maxBytes) → ByteArray. Ana
iş parçacığını bekletmez; okunamayan görselde veya bellek yetmezse "unreadable" hatası.
PhotoShrinker.kt (yalnız Android SDK, yeni paket yok): önce boyutu oku, inSampleSize ile küçük çöz, EXIF yönünü uygula,
en uzun kenarı maxSide yap, beyaz zemine çiz, JPEG kalite 80/70/60/50 dene; sığmazsa kenarı 3/4'e indirip yinele.
```

### P-18.2 – Seçme ve saklama
```text
lib/features/faults/data/fault_photo_picker.dart: FaultPhotoPicker.pick(camera, limit) ve recover();
DeviceFaultPhotoPicker image_picker ile seçer, 1280 piksel ve 200 KB'a küçültür, geçici dosyayı siler. Hatalar:
"Kamera açılamadı. Galeriden seçmeyi deneyin.", "Fotoğraf okunamadı. Başka bir fotoğraf seçin.". recover Android
uygulamayı kapattığında çekilmiş fotoğrafı geri alır.
lib/features/faults/data/fault_photo_repository.dart: fault_reports/{id}/photos/{1..3} {data: Blob, createdAt};
maxPhotos 3. get önce kopyaya, yoksa sunucuya bakar. upload hatasında belge sunucuda varsa başarı sayar.
```

### P-18.3 – Gönderim durumu
```text
lib/features/faults/providers/fault_photo_providers.dart: FaultPhotoKey (faultId, slot), faultPhotoProvider (bulunan
fotoğraf 5 dakika bellekte), PhotoUploadStatus (sending, failed, done), FaultPhotoUploads (sendAll, send, retry).
Arıza önce kaydedilir; fotoğraflar arka planda, birbirinden bağımsız gider. Yavaş veya başarısız fotoğraf arızayı
geciktirmez ve kaybettirmez. Oturum değişince durum sıfırlanır.
```

## Kabul Kriterleri
- **AC-18.1** Arıza fotoğraftan önce kaydedilir; yavaş veya başarısız fotoğraf onu etkilemez. Test: fault_photo_test.dart
- **AC-18.3** Android uygulamayı kapattıysa çekilen fotoğraf geri gelir. Test: fault_photo_test.dart
- **AC-18.7** Fotoğraf Android'de küçük ve dik bir JPEG olur. Test: integration_test/fault_photo_test.dart
- **AC-18.9** Fotoğraflar sayfa açılışını yavaşlatmaz. Denetim: performance_test.dart süreleri; geçme sınırı yok.
- **AC-18.10** Fotoğraflar arıza akışının kalanını değiştirmez. Denetim: tüm Flutter testleri, app_flow_test.dart

## Kapsam Dışı
Firebase Storage, başka dosya türü, fotoğraf düzenleme/silme, sensör alarmı, arıza durumunun iş emriyle otomatik
değişmesi.

## Çıktılar
lib/features/faults/{models,data,providers}/, MainActivity.kt, PhotoShrinker.kt
