# 5 – Dashboard modülü: yetkiler

Erişimin tek kaynağı Authorization.md dosyasıdır; burada modüle özgü kısım yer alır. Modül tanımı: base.md.

**Amaç:** Her rolün yalnız okuyabildiği kayıtları saydırmak.

**Bağlam:** P-5.1 sorguları. İlgili koleksiyon kuralları P-6.5, P-7.4, P-8.4 ve P-9.4'te yazılır.

## Promptlar

### P-5.3 – Kapsam testleri
```text
rules.test.mjs: pano sayım sorgularını her rol için dene; her testi ilgili koleksiyonun kuralları yazıldığında ekle.
Kapsamlı sorgu geçer; Operator'ün reporterId'siz arıza,
Technician'ın assignedTechnicianId'siz iş emri ve performedById'siz bakım sayımı reddedilir.
Uygulama yetki reddinde daha geniş veya farklı bir sorguya düşmez. Panoya özel Rules yazma; gereken indeksleri
firestore.indexes.json'a ekle.
```

## Kabul Kriterleri
- **AC-5.2** Operator ve Technician sayıları kendi kapsamıyla sınırlıdır. Test: dashboard_test.dart, rules.test.mjs

## Kapsam Dışı
Önceden hesaplanan özet belgesi, yetkisiz veriyi istemcide süzme.

## Çıktılar
firestore-tests/rules.test.mjs, firestore.indexes.json
