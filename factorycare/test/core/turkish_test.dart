import 'dart:convert';
import 'dart:io';

import 'package:factorycare/core/text/turkish.dart';
import 'package:factorycare/features/machines/data/machine_validation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_auth_repository.dart';
import '../support/pump_app.dart';

void main() {
  test('Turkish case pairs', () {
    expect(turkishLower('IĞDIR İŞÇİ ÇÖŞÜ'), 'ığdır işçi çöşü');
    expect(turkishUpper('ığdır işçi çöşü'), 'IĞDIR İŞÇİ ÇÖŞÜ');
  });

  test('AC-14.3 search ignores case for Turkish and for ASCII brand names', () {
    bool finds(String text, String q) => searchKey(text).contains(searchKey(q));
    expect(finds('IŞIK Presi', 'ışık'), isTrue);
    expect(finds('Işık Presi', 'IŞIK'), isTrue);
    expect(finds('İSMAİL Çağrı', 'ismail çağ'), isTrue);
    expect(finds('SIEMENS Motor', 'siemens'), isTrue);
    expect(finds('Öğütücü', 'ÖĞÜTÜCÜ'), isTrue);
    expect(finds('Şanzıman', 'sanz'), isFalse);
  });

  test('prefix search tries the Turkish spellings', () {
    expect(prefixVariants('ışık presi'), contains('Işık Presi'));
    expect(prefixVariants('IŞIK PRESİ'), contains('Işık Presi'));
    expect(prefixVariants('izmir'), containsAll(['izmir', 'Izmir', 'İzmir']));
    expect(prefixVariants('Pres'), {'Pres'});
    expect(prefixVariants(''), isEmpty);
  });

  test('a code with Turkish letters gets a clear message', () {
    expect(MachineValidators.code('şnz-01'), contains('Ç, Ğ, İ, Ö, Ş, Ü'));
    expect(MachineValidators.code('snz-01'), isNull);
  });

  testWidgets('AC-14.4 the whole app runs in the Turkish locale', (
    tester,
  ) async {
    await pumpApp(tester, FakeAuthRepository());
    final context = tester.element(find.byType(Scaffold).first);
    expect(Localizations.localeOf(context), appLocale);
    expect(MaterialLocalizations.of(context).cancelButtonLabel, 'İptal');
    expect(
      MaterialLocalizations.of(context).formatMonthYear(DateTime(2026, 8)),
      'Ağustos 2026',
    );
  });

  test(
    'AC-14.5 source files are valid UTF-8 without BOM or corrupted letters',
    () {
      final corrupted = RegExp(
        '[ÃÄÅ][\u0080-\u00bf\u0152-\u0178]|\ufffd|[ðþýÐÞÝ]',
      );
      for (final f in Directory('lib').listSync(recursive: true)) {
        if (f is! File || !f.path.endsWith('.dart')) continue;
        final bytes = f.readAsBytesSync();
        expect(bytes.take(3), isNot([0xEF, 0xBB, 0xBF]), reason: f.path);
        expect(utf8.decode(bytes), isNot(contains(corrupted)), reason: f.path);
      }
    },
  );
}
