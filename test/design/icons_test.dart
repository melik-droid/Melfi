import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/design/icons.dart';

void main() {
  test('icon styles use the bundled Phosphor font families', () {
    expect(Ph.house.fontFamily, 'PhosphorRegular');
    expect(PhFill.house.fontFamily, 'PhosphorFill');
    expect(PhBold.check.fontFamily, 'PhosphorBold');
    expect(Ph.house.codePoint, 0xe2c2);
  });

  testWidgets('a Phosphor icon renders without errors', (t) async {
    await t.pumpWidget(const Directionality(
      textDirection: TextDirection.ltr,
      child: Icon(Ph.house, size: 24),
    ));
    expect(find.byIcon(Ph.house), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
