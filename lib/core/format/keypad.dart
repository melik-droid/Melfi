import 'money.dart';

/// The amount keypad. `typed` holds digits and at most one comma.
const _maxWholeDigits = 7;
const _maxDecimals = 2;

/// [typed] after pressing [key]: `0`–`9`, `,` or `del`.
String pressKey(String typed, String key) {
  if (key == 'del') {
    return typed.isEmpty ? typed : typed.substring(0, typed.length - 1);
  }
  final comma = typed.indexOf(',');
  if (key == ',') {
    return comma >= 0 ? typed : '${typed.isEmpty ? '0' : typed},';
  }
  if (comma >= 0) {
    return typed.length - comma - 1 < _maxDecimals ? '$typed$key' : typed;
  }
  if (typed == '' || typed == '0') return key;
  return typed.length < _maxWholeDigits ? '$typed$key' : typed;
}

/// The typed amount in kuruş.
int typedKurus(String typed) {
  final parts = typed.split(',');
  final lira = int.tryParse(parts[0]) ?? 0;
  final decimals = parts.length > 1 ? parts[1].padRight(_maxDecimals, '0') : '';
  return lira * 100 + (int.tryParse(decimals) ?? 0);
}

/// [typed] as shown on the keypad: `₺1.234,5`.
String typedText(String typed) {
  final parts = typed.split(',');
  final lira = groupThousands(int.tryParse(parts[0]) ?? 0);
  return '₺$lira${parts.length > 1 ? ',${parts[1]}' : ''}';
}

/// What to type to get [kurus]: `1234,50`, `5000`; empty for zero.
String typedFrom(int kurus) {
  if (kurus == 0) return '';
  final abs = kurus.abs();
  final decimals = abs % 100 == 0
      ? ''
      : ',${(abs % 100).toString().padLeft(2, '0')}';
  return '${abs ~/ 100}$decimals';
}
