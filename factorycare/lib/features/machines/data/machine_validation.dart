// P-6.1 – Makine modeli ve doğrulama
import '../models/machine.dart';

/// Client-side validation (UX). Firestore Rules enforce the same constraints
/// server-side; uniqueness and reference checks happen in the repository.
abstract final class MachineValidators {
  static final _code = RegExp(r'^[A-Z0-9][A-Z0-9._-]*$');

  static String? name(String? v) {
    final t = v?.trim() ?? '';
    if (t.isEmpty) return 'Makine adı gerekli.';
    if (t.length > 100) return 'Makine adı en fazla 100 karakter olabilir.';
    return null;
  }

  static String? code(String? v) {
    final t = normalizeCode(v ?? '');
    if (t.isEmpty) return 'Makine kodu gerekli.';
    if (t.length < 2 || t.length > 30) {
      return 'Makine kodu 2-30 karakter olmalı.';
    }
    if (!_code.hasMatch(t)) {
      return 'Kod yalnızca A-Z harfleri (Ç, Ğ, İ, Ö, Ş, Ü olmadan), rakam, nokta, tire ve alt çizgi içerebilir.';
    }
    return null;
  }

  static String? required(Object? v, String message) =>
      (v == null || (v is String && v.trim().isEmpty)) ? message : null;

  static String? optionalText(
    String? v, {
    int max = 100,
    String field = 'Alan',
  }) => (v != null && v.trim().length > max)
      ? '$field en fazla $max karakter olabilir.'
      : null;

  static String? notes(String? v) =>
      optionalText(v, max: 1000, field: 'Notlar');

  static String? commissionedAt(DateTime? v, DateTime now) =>
      (v != null && v.isAfter(now))
      ? 'Devreye alma tarihi gelecekte olamaz.'
      : null;

  /// Full-form validation used by the repository before writing.
  static Map<String, String> validate(MachineInput i, DateTime now) {
    final errors = <String, String>{};
    void put(String k, String? m) {
      if (m != null) errors[k] = m;
    }

    put('name', name(i.name));
    put('code', code(i.code));
    put(
      'productionLineId',
      required(i.productionLineId, 'Üretim hattı seçin.'),
    );
    put('categoryId', required(i.categoryId, 'Makine kategorisi seçin.'));
    put('manufacturer', optionalText(i.manufacturer, field: 'Üretici'));
    put('model', optionalText(i.model, field: 'Model'));
    put('serialNumber', optionalText(i.serialNumber, field: 'Seri numarası'));
    put('notes', notes(i.notes));
    put('commissionedAt', commissionedAt(i.commissionedAt, now));
    return errors;
  }
}
