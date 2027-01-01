// P-9.1 – Bakım modelleri ve doğrulama
import '../models/maintenance.dart';

abstract final class MaintenanceValidators {
  static String? name(String? v) {
    final t = v?.trim() ?? '';
    if (t.isEmpty) return 'Plan adı gerekli.';
    if (t.length < 3) return 'Plan adı en az 3 karakter olmalı.';
    if (t.length > 120) return 'Plan adı en fazla 120 karakter olabilir.';
    return null;
  }

  static String? machine(String? v) =>
      (v == null || v.isEmpty) ? 'Makine seçin.' : null;

  static String? interval(Object? v) {
    final n = v is int ? v : int.tryParse('${v ?? ''}'.trim());
    if (n == null) return 'Aralık gün olarak tam sayı olmalı.';
    if (n <= 0) return 'Aralık 0\'dan büyük olmalı.';
    if (n > 3650) return 'Aralık en fazla 3650 gün olabilir.';
    return null;
  }

  /// A new due date must not be before today.
  static String? nextDue(DateTime? v, DateTime now) {
    if (v == null) return 'Sonraki bakım tarihi gerekli.';
    final today = DateTime(now.year, now.month, now.day);
    return DateTime(v.year, v.month, v.day).isBefore(today)
        ? 'Sonraki bakım tarihi geçmişte olamaz.'
        : null;
  }

  static String? description(String? v) => (v != null && v.trim().length > 1000)
      ? 'Açıklama en fazla 1000 karakter olabilir.'
      : null;

  static String? checklist(List<String> items) {
    if (items.length > 30) return 'En fazla 30 görev girilebilir.';
    if (items.any((i) => i.length > 200)) {
      return 'Her görev en fazla 200 karakter olabilir.';
    }
    return null;
  }

  static String? summary(String? v) {
    final t = v?.trim() ?? '';
    if (t.isEmpty) return 'Bakım özeti gerekli.';
    if (t.length < 3) return 'Bakım özeti en az 3 karakter olmalı.';
    if (t.length > 2000) return 'Bakım özeti en fazla 2000 karakter olabilir.';
    return null;
  }

  /// Empty is fine (optional); otherwise a whole number 0..10000.
  static String? duration(String? v) {
    final t = v?.trim() ?? '';
    if (t.isEmpty) return null;
    final n = int.tryParse(t);
    if (n == null || n < 0) {
      return 'Süre dakika olarak 0 veya daha büyük tam sayı olmalı.';
    }
    if (n > 10000) return 'Süre en fazla 10000 dakika olabilir.';
    return null;
  }

  static Map<String, String> validatePlan(
    PlanInput i,
    DateTime now, {
    bool checkDue = true,
  }) {
    final e = <String, String>{};
    void put(String k, String? m) {
      if (m != null) e[k] = m;
    }

    put('name', name(i.name));
    put('machineId', machine(i.machineId));
    put('intervalDays', interval(i.intervalDays));
    if (checkDue) put('nextDueAt', nextDue(i.nextDueAt, now));
    put('description', description(i.description));
    put('taskChecklist', checklist(i.taskChecklist));
    return e;
  }

  static Map<String, String> validateRecord(RecordInput i) {
    final e = <String, String>{};
    void put(String k, String? m) {
      if (m != null) e[k] = m;
    }

    put('summary', summary(i.summary));
    put('machineId', machine(i.machineId));
    if (i.durationMinutes != null) {
      put('durationMinutes', duration('${i.durationMinutes}'));
    }
    return e;
  }
}
