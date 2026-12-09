/// The parts of Turkish grammar the translations cannot hold: endings that
/// follow the last sound of a name or a number. English gets plain words.
library;

import 'l10n.dart';

extension Grammar on AppLocalizations {
  bool get _turkish => localeName == 'tr';

  /// [n] as a day in a schedule: `12’si`, `3’ü`; in English `12th`, `3rd`.
  String scheduleDay(int n) => _turkish ? _trPossessive(n) : _ordinal(n);

  /// [n] with the ending that leads into a following noun: `50'si`; in English
  /// just `50`.
  String numberWithEnding(int n) => _turkish ? trNumberPossessive(n) : '$n';

  /// What a month's figures are compared to: `Ekim'in 28'ine`, or `Ekim'e` for
  /// a whole month; in English `October 28`, or `October`.
  String compareTarget(int month, int? day) {
    if (!_turkish) {
      return day == null ? monthName(month) : dateDay('$day', monthName(month));
    }
    return day == null
        ? trMonthDative(month)
        : '${trMonthGenitive(month)} ${trDayDative(day)}';
  }
}

String _ordinal(int n) {
  final teen = n % 100 >= 11 && n % 100 <= 13;
  final ending = teen
      ? 'th'
      : switch (n % 10) {
          1 => 'st',
          2 => 'nd',
          3 => 'rd',
          _ => 'th',
        };
  return '$n$ending';
}

/// `12’si`, `3’ü`, `10’u`: the day with its Turkish possessive ending.
String _trPossessive(int n) {
  const ones = ['', 'i', 'si', 'ü', 'ü', 'i', 'sı', 'si', 'i', 'u'];
  final suffix = n % 10 != 0 ? ones[n % 10] : (n == 20 ? 'si' : 'u');
  return '$n’$suffix';
}

const _genitive = [
  "Ocak'ın",
  "Şubat'ın",
  "Mart'ın",
  "Nisan'ın",
  "Mayıs'ın",
  "Haziran'ın",
  "Temmuz'un",
  "Ağustos'un",
  "Eylül'ün",
  "Ekim'in",
  "Kasım'ın",
  "Aralık'ın",
];

const _dative = [
  "Ocak'a",
  "Şubat'a",
  "Mart'a",
  "Nisan'a",
  "Mayıs'a",
  "Haziran'a",
  "Temmuz'a",
  "Ağustos'a",
  "Eylül'e",
  "Ekim'e",
  "Kasım'a",
  "Aralık'a",
];

/// `Ekim'in`.
String trMonthGenitive(int month) => _genitive[month - 1];

/// `Ekim'e`.
String trMonthDative(int month) => _dative[month - 1];

/// `28'ine`: the suffix follows the last word spoken, the ones or else the
/// tens (bir, iki, üç, dört, beş, altı, yedi, sekiz, dokuz; on, yirmi, otuz).
String trDayDative(int day) {
  const ones = [
    '',
    "'ine",
    "'sine",
    "'üne",
    "'üne",
    "'ine",
    "'sına",
    "'sine",
    "'ine",
    "'una",
  ];
  const tens = ['', "'una", "'sine", "'una"];
  final suffix = day % 10 != 0 ? ones[day % 10] : tens[day ~/ 10];
  return '$day$suffix';
}

/// `25'i`, `2'si`, `40'ı`: [n] with the possessive ending, for 0 to 100.
String trNumberPossessive(int n) {
  const ones = ['', "'i", "'si", "'ü", "'ü", "'i", "'sı", "'si", "'i", "'u"];
  const tens = [
    "'ı",
    "'u",
    "'si",
    "'u",
    "'ı",
    "'si",
    "'ı",
    "'i",
    "'i",
    "'ı",
    "'ü",
  ];
  final suffix = n % 10 != 0 ? ones[n % 10] : tens[(n ~/ 10).clamp(0, 10)];
  return '$n$suffix';
}
