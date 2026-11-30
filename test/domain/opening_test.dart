import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/domain/opening.dart';

void main() {
  final open = DateTime(2026, 11, 30, 12);

  test('a later date counts whenever it was entered', () {
    expect(
      countsAfterOpening(
        date: DateTime(2026, 12, 1),
        createdAt: DateTime(2026, 11, 29),
        openingAt: open,
      ),
      isTrue,
    );
  });

  test('an earlier date never counts', () {
    expect(
      countsAfterOpening(
        date: DateTime(2026, 11, 29),
        createdAt: DateTime(2026, 11, 30, 13),
        openingAt: open,
      ),
      isFalse,
    );
  });

  test('the opening day counts only when entered after the opening', () {
    expect(
      countsAfterOpening(
        date: DateTime(2026, 11, 30),
        createdAt: DateTime(2026, 11, 30, 11, 59, 59),
        openingAt: open,
      ),
      isFalse,
    );
    expect(
      countsAfterOpening(
        date: DateTime(2026, 11, 30),
        createdAt: open,
        openingAt: open,
      ),
      isTrue,
    );
  });
}
