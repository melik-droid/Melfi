import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/domain/card_cycle.dart';

void main() {
  test('last cut is on or before today', () {
    expect(lastCut(25, DateTime(2026, 11, 30)), DateTime(2026, 11, 25));
    expect(lastCut(25, DateTime(2026, 11, 25)), DateTime(2026, 11, 25));
    expect(lastCut(25, DateTime(2026, 11, 24)), DateTime(2026, 10, 25));
  });

  test('cut days clamp to short months', () {
    expect(lastCut(31, DateTime(2026, 2, 28)), DateTime(2026, 2, 28));
    expect(lastCut(31, DateTime(2026, 3, 15)), DateTime(2026, 2, 28));
    expect(lastCut(30, DateTime(2026, 1, 10)), DateTime(2025, 12, 30));
  });

  test('next cut on or after a day', () {
    expect(
      nextCutOnOrAfter(25, DateTime(2026, 11, 28)),
      DateTime(2026, 12, 25),
    );
    expect(
      nextCutOnOrAfter(25, DateTime(2026, 11, 25)),
      DateTime(2026, 11, 25),
    );
    expect(nextCutOnOrAfter(31, DateTime(2026, 4, 1)), DateTime(2026, 4, 30));
  });

  test('due date is the first one after the cut', () {
    expect(dueAfter(DateTime(2026, 11, 25), 5), DateTime(2026, 12, 5));
    expect(dueAfter(DateTime(2026, 11, 5), 25), DateTime(2026, 11, 25));
    expect(dueAfter(DateTime(2026, 11, 25), 25), DateTime(2026, 12, 25));
    expect(dueAfter(DateTime(2026, 1, 31), 31), DateTime(2026, 2, 28));
    expect(dueAfter(DateTime(2026, 12, 20), 3), DateTime(2027, 1, 3));
  });
}
