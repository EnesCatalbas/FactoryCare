# 6 – Makine yönetimi modülü

Yetkiler: authz.md. Ekranlar: MachineScreen.md, DefinitionsScreen.md.

**Amaç:** Makineleri ve bağlı oldukları fabrika, bölüm, üretim hattı, kategori ve depo tanımlarını yönetmek.

**Bağlam:** P-1.2 hata/transaction, P-14.1 prefixVariants, P-17.1 kopya kalıbı, P-3.3 sessionScopeProvider.

## Promptlar

### P-6.1 – Makine modeli ve doğrulama
```text
lib/features/machines/models/machine.dart: MachineStatus (operational Çalışıyor, under_maintenance Bakımda,
out_of_service Hizmet dışı, inactive Devre dışı), Machine (tryParse; geçersiz enum veya eksik zorunlu alan → null;
isActive = inactive değil; toInput), MachineInput (normalized: kırpar, kodu büyütür, boş isteğe bağlıyı null yapar),
normalizeCode.
lib/features/machines/data/machine_validation.dart: MachineValidators. Ad 1–100; kod 2–30 ve
^[A-Z0-9][A-Z0-9._-]*$; hat ve kategori zorunlu; üretici/model/seri no ≤100; notlar ≤1000; devreye alma tarihi
gelecekte olamaz. Mesajlar alanı ve kuralı söyler: "Makine adı gerekli.", "Makine kodu 2-30 karakter olmalı.",
"Üretim hattı seçin.", "Makine kategorisi seçin.", "Devreye alma tarihi gelecekte olamaz.".
```

### P-6.2 – Makine repository
```text
lib/features/machines/data/machine_repository.dart: MachineFilters(lineId, status, search), MachinePage,
MachineRepository ve FirestoreMachineRepository. Sayfa boyu 20.
- Aramasız liste: productionLineId ve status eşitlik filtreleri, name sırası, startAfterDocument ile sayfalama.
- Arama: kodda büyük harfli, adda prefixVariants başlangıç sorguları (startAt/endAt + \uf8ff) paralel çalışır;
  sonuçlar tekilleştirilir, hat/durum istemcide süzülür, ada göre sıralanır; bir sorgu dolduysa truncated = true.
- create/update: doğrula; hat, kategori ve aynı kodu paralel oku. Olmayan referans, devre dışı yeni referans ve
  kullanılan kod ("Bu kod başka bir makinede kullanılıyor.") için alan hatası ver. Değişmeyen devre dışı referans kabul edilir.
- Güncellemede boş isteğe bağlı alan FieldValue.delete() olur. setStatus yalnız status ve updatedAt yazar. Silme yok.
```

### P-6.3 – Tanımlar: model ve repository
```text
lib/features/machines/models/reference_item.dart: ReferenceKind (factories, departments, production_lines,
machine_categories, warehouses), ReferenceItem (display "Ad (KOD)"), ReferenceInput, ReferenceCatalog (bulucular,
lineLocation "Fabrika › Hat", activeLines, activeCategories).
lib/features/machines/data/reference_repository.dart: loadCatalog (dört tür paralel), list, create, update,
setActive, delete; tür başına ad sıralı en çok 200 kayıt.
- Ad ≤100, kod ≤30 zorunlu; kod büyütülür (depo kodu hariç). Hatta fabrika zorunludur. Kod tür içinde, hatta
  fabrika içinde tekildir. Seçilen fabrika ve bölüm var olmalıdır.
- delete: transaction içinde kaydı okur, hâlâ aktifse reddeder. Kullanan koleksiyonlarda sunucudan birer kayıt arar;
  varsa kullanan türleri yazan hatayla durur, yoksa siler. Kullananlar: fabrika → hat, bölüm, depo, kullanıcı; bölüm →
  hat, kullanıcı; hat ve kategori → makine; depo → yedek parça, stok hareketi.
```

### P-6.4 – Sağlayıcılar
```text
lib/features/machines/providers/machine_providers.dart: repository sağlayıcıları (sunucu ve yerel), referenceCatalog
(bellekte kalır), referenceList(kind), machineDetail/localMachine(id), machineLabels (ilk 200 makine, "Ad (KOD)",
5 dakika bellekte), MachineListState ve MachineListController (setFilters, refresh, loadMore; P-17.1 kalıbı; yenilemede
eski kayıtlar kalır, yetki reddinde silinir, loadMore hatası ayrı tutulur). Hiçbir sağlayıcı kendiliğinden yeniden denemez.
invalidateMachineData(ref, machineId): liste, etiket ve detayı yeniler.
```

## Kabul Kriterleri
- **AC-6.2** Kullanılan kod veya eksik referans reddedilir. Test: machine_test.dart

## Kapsam Dışı
Makine fotoğrafı ve dosya eki, IoT, alt dizi araması, toplu içe aktarma.

## Çıktılar
lib/features/machines/{models,data,providers}/
