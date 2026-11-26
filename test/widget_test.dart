import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/core/constants/tr_finance_defaults.dart';
import 'package:melfi/core/utils/money.dart';

void main() {
  test('AppCurrency and MoneyUtils smoke test', () {
    expect(
      MoneyUtils.formatKurus(125075, currency: AppCurrency.tryLira),
      contains('1.250,75'),
    );
    expect(AppCurrency.fromCode('USD'), AppCurrency.usd);
  });
}
