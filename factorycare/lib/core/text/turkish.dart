// P-14.1 – Türkçe metin desteği
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

/// The app is Turkish only. Without this locale Flutter shapes text as English:
/// Roboto then joins "fi" into one glyph without the dot of the i ("fişi" looks
/// like "fışi"), and Material dialogs show English texts.
const appLocale = Locale('tr', 'TR');
const appSupportedLocales = [appLocale];
const appLocalizationsDelegates = GlobalMaterialLocalizations.delegates;

/// Dart's own case conversion is not language aware: it turns I into i and i
/// into I, but Turkish pairs are ı/I and i/İ.
String turkishLower(String s) =>
    s.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();

String turkishUpper(String s) =>
    s.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();

/// Key for case-insensitive search in loaded lists. ı and i are treated as the
/// same letter, so "ışık" finds "IŞIK" and "siemens" still finds "SIEMENS".
String searchKey(String s) =>
    s.trim().replaceAll('İ', 'i').toLowerCase().replaceAll('ı', 'i');

/// Spellings to try for a Firestore prefix search, which is case-sensitive: as
/// typed, first letter upper-case (plain and Turkish) and Turkish title case.
Set<String> prefixVariants(String term) {
  if (term.isEmpty) return const {};
  final rest = term.substring(1);
  return {
    term,
    term[0].toUpperCase() + rest,
    turkishUpper(term[0]) + rest,
    [
      for (final w in term.split(' '))
        w.isEmpty ? w : turkishUpper(w[0]) + turkishLower(w.substring(1)),
    ].join(' '),
  };
}
