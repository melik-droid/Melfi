import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/domain/installments.dart';

void main() {
  test('the leftover kuruş goes on the first installment', () {
    expect(splitInstallments(100000, 3), [33334, 33333, 33333]);
    expect(splitInstallments(600000, 6), List.filled(6, 100000));
    expect(splitInstallments(500, 1), [500]);
  });

  test('the split always adds up to the total', () {
    for (final count in [2, 5, 7, 12, 36]) {
      expect(splitInstallments(123457, count).reduce((a, b) => a + b), 123457);
    }
  });

  test('count and total are checked', () {
    expect(() => splitInstallments(2, 3), throwsArgumentError);
    expect(() => splitInstallments(10000, 37), throwsArgumentError);
    expect(() => splitInstallments(10000, 0), throwsArgumentError);
  });

  test('installment 1 is on the next cut on or after the purchase', () {
    expect(installmentCuts(25, DateTime(2026, 11, 10), 2), [
      DateTime(2026, 11, 25),
      DateTime(2026, 12, 25),
    ]);
    expect(installmentCuts(25, DateTime(2026, 11, 25), 1), [
      DateTime(2026, 11, 25),
    ]);
    expect(installmentCuts(25, DateTime(2026, 11, 28), 3), [
      DateTime(2026, 12, 25),
      DateTime(2027, 1, 25),
      DateTime(2027, 2, 25),
    ]);
  });

  test('short months clamp each cut without drifting', () {
    expect(installmentCuts(31, DateTime(2027, 1, 31), 3), [
      DateTime(2027, 1, 31),
      DateTime(2027, 2, 28),
      DateTime(2027, 3, 31),
    ]);
    expect(installmentCuts(30, DateTime(2026, 12, 31), 2), [
      DateTime(2027, 1, 30),
      DateTime(2027, 2, 28),
    ]);
  });
}
