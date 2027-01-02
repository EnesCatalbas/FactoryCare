# 12 – Raporlama modülü: yetkiler

Erişimin tek kaynağı Authorization.md dosyasıdır; burada modüle özgü kısım yer alır. Modül tanımı: base.md.

**Amaç:** Raporu kullanıcının okuyabildiği kayıtlarla sınırlamak.

**Bağlam:** P-12.1 sorguları ve P-6–P-9 koleksiyon kuralları; rapora özel Rules yoktur.

## Promptlar

### P-12.3 – Rapor kapsam testleri
```text
rules.test.mjs: her rolün rapor sayım ve liste sorgusunu Rules ile dene; kapsam filtresi olmayan Operator ve Technician sorgusu
reddedilir. Gereken bütün birleşimleri firestore.indexes.json'a ekle. Yetkisiz veriyi istemcide süzme.
```

## Kabul Kriterleri
- **AC-12.2** Technician ve Operator yalnız kendi kapsamını sorgular. Test: reporting_test.dart, rules.test.mjs

## Kapsam Dışı
Teknisyen ve operatör için başkalarının özet sayıları.

## Çıktılar
firestore-tests/rules.test.mjs, firestore.indexes.json
