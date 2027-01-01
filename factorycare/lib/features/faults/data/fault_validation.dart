// P-7.1 – Arıza modeli ve doğrulama
import '../models/fault_report.dart';

abstract final class FaultValidators {
  static String? title(String? v) {
    final t = v?.trim() ?? '';
    if (t.isEmpty) return 'Başlık gerekli.';
    if (t.length < 3) return 'Başlık en az 3 karakter olmalı.';
    if (t.length > 120) return 'Başlık en fazla 120 karakter olabilir.';
    return null;
  }

  static String? description(String? v) {
    final t = v?.trim() ?? '';
    if (t.isEmpty) return 'Açıklama gerekli.';
    if (t.length < 10) return 'Açıklama en az 10 karakter olmalı.';
    if (t.length > 2000) return 'Açıklama en fazla 2000 karakter olabilir.';
    return null;
  }

  static String? machine(String? v) =>
      (v == null || v.isEmpty) ? 'Makine seçin.' : null;

  static String? summary(String? v) {
    final t = v?.trim() ?? '';
    if (t.isEmpty) return 'Çözüm özeti gerekli.';
    if (t.length > 2000) return 'Çözüm özeti en fazla 2000 karakter olabilir.';
    return null;
  }

  static Map<String, String> validate(FaultInput i) {
    final e = <String, String>{};
    void put(String k, String? m) {
      if (m != null) e[k] = m;
    }

    put('machineId', machine(i.machineId));
    put('title', title(i.title));
    put('description', description(i.description));
    return e;
  }
}
