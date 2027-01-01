// P-10.1 – Stok modelleri ve doğrulama
import '../models/inventory.dart';

abstract final class InventoryValidators {
  static num? parseNumber(String? v) =>
      num.tryParse((v ?? '').trim().replaceAll(',', '.'));

  static String? name(String? v) {
    final t = v?.trim() ?? '';
    if (t.isEmpty) return 'Parça adı gerekli.';
    if (t.length < 2) return 'Parça adı en az 2 karakter olmalı.';
    if (t.length > 120) return 'Parça adı en fazla 120 karakter olabilir.';
    return null;
  }

  static String? code(String? v) {
    final t = v?.trim() ?? '';
    if (t.isEmpty) return 'Parça kodu gerekli.';
    if (t.length > 40) return 'Parça kodu en fazla 40 karakter olabilir.';
    return null;
  }

  static String? unit(String? v) {
    final t = v?.trim() ?? '';
    if (t.isEmpty) return 'Birim gerekli.';
    if (t.length > 20) return 'Birim en fazla 20 karakter olabilir.';
    return null;
  }

  static String? reorderLevel(String? v) {
    final n = parseNumber(v);
    if (n == null) return 'Yeniden sipariş eşiği sayı olmalı.';
    if (n < 0) return 'Eşik 0 veya daha büyük olmalı.';
    return null;
  }

  static String? description(String? v) => (v != null && v.trim().length > 500)
      ? 'Açıklama en fazla 500 karakter olabilir.'
      : null;

  static String? warehouseName(String? v) {
    final t = v?.trim() ?? '';
    if (t.isEmpty) return 'Depo adı gerekli.';
    if (t.length > 80) return 'Depo adı en fazla 80 karakter olabilir.';
    return null;
  }

  static String? warehouseCode(String? v) {
    final t = v?.trim() ?? '';
    if (t.isEmpty) return 'Depo kodu gerekli.';
    if (t.length > 20) return 'Depo kodu en fazla 20 karakter olabilir.';
    return null;
  }

  static String? quantity(String? v) {
    final n = parseNumber(v);
    if (n == null) return 'Miktar sayı olmalı.';
    if (n <= 0) return 'Miktar 0\'dan büyük olmalı.';
    if (n > 1000000) return 'Miktar en fazla 1.000.000 olabilir.';
    return null;
  }

  static String? note(String? v, {required bool required}) {
    final t = v?.trim() ?? '';
    if (required && t.isEmpty) return 'Düzeltme için gerekçe yazın.';
    if (t.length > 300) return 'Not en fazla 300 karakter olabilir.';
    return null;
  }

  static Map<String, String> validatePart(PartInput i) {
    final e = <String, String>{};
    void put(String k, String? m) {
      if (m != null) e[k] = m;
    }

    put('name', name(i.name));
    put('code', code(i.code));
    put('unit', unit(i.unit));
    put(
      'reorderLevel',
      i.reorderLevel < 0 ? 'Eşik 0 veya daha büyük olmalı.' : null,
    );
    put('description', description(i.description));
    return e;
  }

  static Map<String, String> validateMovement(MovementInput i) {
    final e = <String, String>{};
    if (i.sparePartId.isEmpty) e['sparePartId'] = 'Parça seçin.';
    if (i.warehouseId.isEmpty) e['warehouseId'] = 'Depo seçin.';
    if (i.quantity <= 0) e['quantity'] = 'Miktar 0\'dan büyük olmalı.';
    if (i.quantity > 1000000) {
      e['quantity'] = 'Miktar en fazla 1.000.000 olabilir.';
    }
    final n = note(i.note, required: i.type == MovementType.adjustment);
    if (n != null) e['note'] = n;
    return e;
  }
}
