/// Money is an integer number of kuruş everywhere in the app.
library;

const _minus = '−';

/// How numbers are written: the mark between thousands and the decimal mark.
class Numerals {
  const Numerals(this.group, this.decimal, {required this.thousand});

  /// Turkish: `1.234,50`.
  static const tr = Numerals('.', ',', thousand: 'B');

  /// English: `1,234.50`.
  static const en = Numerals(',', '.', thousand: 'K');

  /// The numerals for a language code; anything but Turkish is English.
  static Numerals of(String languageCode) => languageCode == 'tr' ? tr : en;

  final String group;
  final String decimal;

  /// What one thousand is called in a short amount: `12,4 B`, `12.4K`.
  final String thousand;

  /// The space before [thousand] in a short amount.
  String get thousandGap => this == tr ? ' ' : '';
}

/// `₺13.550`, `₺99,99`, `−₺1.150`; in English `₺13,550`, `₺99.99`.
///
/// Kuruş are shown only when [showKurus] and they are not zero; without them
/// the value is rounded half away from zero to whole lira.
String formatMoney(
  int kurus, {
  bool showKurus = true,
  bool hidden = false,
  bool plusSign = false,
  Numerals numerals = Numerals.tr,
}) {
  final abs = kurus.abs();
  final withKurus = showKurus && abs % 100 != 0;
  final lira = withKurus ? abs ~/ 100 : (abs + 50) ~/ 100;
  final isZero = lira == 0 && !withKurus;
  final sign = isZero
      ? ''
      : kurus < 0
      ? _minus
      : plusSign
      ? '+'
      : '';
  if (hidden) return '$sign₺***';
  final decimals = withKurus
      ? '${numerals.decimal}${(abs % 100).toString().padLeft(2, '0')}'
      : '';
  return '$sign₺${groupThousands(lira, numerals)}$decimals';
}

/// [value] with a mark between thousands: `1.234.567`, `1,234,567`.
String groupThousands(int value, [Numerals numerals = Numerals.tr]) {
  final digits = value.toString();
  final out = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write(numerals.group);
    out.write(digits[i]);
  }
  return out.toString();
}

/// [kurus] the way it is typed into a field: `-1.250,50`, `5.000`.
String moneyInput(int kurus, [Numerals numerals = Numerals.tr]) {
  final abs = kurus.abs();
  final decimals = abs % 100 == 0
      ? ''
      : '${numerals.decimal}${(abs % 100).toString().padLeft(2, '0')}';
  return '${kurus < 0 ? '-' : ''}${groupThousands(abs ~/ 100, numerals)}$decimals';
}

// sign, optional ₺, plain or grouped lira, optional 1–2 decimals
RegExp _typed(Numerals n) {
  final group = RegExp.escape(n.group);
  final decimal = RegExp.escape(n.decimal);
  return RegExp(
    '^([-−])?₺?(\\d+|\\d{1,3}(?:$group\\d{3})+)(?:$decimal(\\d{1,2}))?\$',
  );
}

final _typedTr = _typed(Numerals.tr);
final _typedEn = _typed(Numerals.en);

/// Kuruş for a typed amount such as `1.234,5` (English: `1,234.5`), or null
/// if it is not one.
int? parseMoney(String input, [Numerals numerals = Numerals.tr]) {
  final match = (numerals == Numerals.tr ? _typedTr : _typedEn).firstMatch(
    input.trim(),
  );
  if (match == null) return null;
  final lira = match[2]!.replaceAll(numerals.group, '');
  if (lira.length > 12) return null;
  final kurus =
      int.parse(lira) * 100 + int.parse((match[3] ?? '').padRight(2, '0'));
  return match[1] == null ? kurus : -kurus;
}

/// A short amount for a small cell: `850`, `12,4 B`, `125 B`; in English
/// `850`, `12.4K`, `125K`. Whole lira, rounded half up.
String shortAmount(
  int kurus, {
  bool hidden = false,
  Numerals numerals = Numerals.tr,
}) {
  if (hidden) return '***';
  final lira = (kurus.abs() + 50) ~/ 100;
  final sign = kurus < 0 && lira != 0 ? _minus : '';
  final unit = '${numerals.thousandGap}${numerals.thousand}';
  if (lira < 1000) return '$sign$lira';
  final tenths = (lira + 50) ~/ 100; // tenths of a thousand
  if (tenths >= 1000) {
    return '$sign${groupThousands((lira + 500) ~/ 1000, numerals)}$unit';
  }
  final decimal = tenths % 10 == 0 ? '' : '${numerals.decimal}${tenths % 10}';
  return '$sign${tenths ~/ 10}$decimal$unit';
}
