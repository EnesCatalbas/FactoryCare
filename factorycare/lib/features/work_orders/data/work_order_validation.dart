// P-8.1 – İş emri modeli ve doğrulama
import '../models/work_order.dart';

abstract final class WorkOrderValidators {
  static String? title(String? v) {
    final t = v?.trim() ?? '';
    if (t.isEmpty) return 'Başlık gerekli.';
    if (t.length < 3) return 'Başlık en az 3 karakter olmalı.';
    if (t.length > 120) return 'Başlık en fazla 120 karakter olabilir.';
    return null;
  }

  static String? machine(String? v) =>
      (v == null || v.isEmpty) ? 'Makine seçin.' : null;

  static String? description(String? v) => (v != null && v.trim().length > 2000)
      ? 'Açıklama en fazla 2000 karakter olabilir.'
      : null;

  /// A due date must not be before today.
  static String? dueAt(DateTime? v, DateTime now) {
    if (v == null) return null;
    final today = DateTime(now.year, now.month, now.day);
    return DateTime(v.year, v.month, v.day).isBefore(today)
        ? 'Termin tarihi geçmişte olamaz.'
        : null;
  }

  static String? completionSummary(String? v) {
    final t = v?.trim() ?? '';
    if (t.isEmpty) return 'Tamamlama özeti gerekli.';
    if (t.length > 2000) return 'Özet en fazla 2000 karakter olabilir.';
    return null;
  }

  static Map<String, String> validate(WorkOrderInput i, DateTime now) {
    final e = <String, String>{};
    void put(String k, String? m) {
      if (m != null) e[k] = m;
    }

    put('title', title(i.title));
    put('machineId', machine(i.machineId));
    put('description', description(i.description));
    put('dueAt', dueAt(i.dueAt, now));
    return e;
  }
}
