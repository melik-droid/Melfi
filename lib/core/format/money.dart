/// Money is an integer number of kuruş everywhere in the app.
library;

const _minus = '−';

/// `₺13.550`, `₺99,99`, `−₺1.150`.
///
/// Kuruş are shown only when [showKurus] and they are not zero; without them
/// the value is rounded half away from zero to whole lira.
String formatMoney(
  int kurus, {
  bool showKurus = true,
  bool hidden = false,
  bool plusSign = false,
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
  if (hidden) return '$sign₺•••';
  final decimals = withKurus
      ? ',${(abs % 100).toString().padLeft(2, '0')}'
      : '';
  return '$sign₺${groupThousands(lira)}$decimals';
}

/// [value] with a dot between thousands: `1.234.567`.
String groupThousands(int value) {
  final digits = value.toString();
  final out = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write('.');
    out.write(digits[i]);
  }
  return out.toString();
}

/// [kurus] the way it is typed into a field: `-1.250,50`, `5.000`.
String moneyInput(int kurus) {
  final abs = kurus.abs();
  final decimals = abs % 100 == 0
      ? ''
      : ',${(abs % 100).toString().padLeft(2, '0')}';
  return '${kurus < 0 ? '-' : ''}${groupThousands(abs ~/ 100)}$decimals';
}

// sign, optional ₺, plain or dot-grouped lira, optional 1–2 decimals
final _typed = RegExp(r'^([-−])?₺?(\d+|\d{1,3}(?:\.\d{3})+)(?:,(\d{1,2}))?$');

/// Kuruş for a typed amount such as `1.234,5`, or null if it is not one.
int? parseMoney(String input) {
  final match = _typed.firstMatch(input.trim());
  if (match == null) return null;
  final lira = match[2]!.replaceAll('.', '');
  if (lira.length > 12) return null;
  final kurus =
      int.parse(lira) * 100 + int.parse((match[3] ?? '').padRight(2, '0'));
  return match[1] == null ? kurus : -kurus;
}

/// A short amount for a small cell: `850`, `12,4 B`, `125 B`. Whole lira,
/// rounded half up; thousands are written `B`.
String shortAmount(int kurus, {bool hidden = false}) {
  if (hidden) return '•••';
  final lira = (kurus.abs() + 50) ~/ 100;
  final sign = kurus < 0 && lira != 0 ? _minus : '';
  if (lira < 1000) return '$sign$lira';
  final tenths = (lira + 50) ~/ 100; // tenths of a thousand
  if (tenths >= 1000) {
    return '$sign${groupThousands((lira + 500) ~/ 1000)} B';
  }
  final decimal = tenths % 10 == 0 ? '' : ',${tenths % 10}';
  return '$sign${tenths ~/ 10}$decimal B';
}
