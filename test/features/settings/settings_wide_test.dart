import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/web.dart';

void main() {
  testWidgets('settings groups form two columns', (t) async {
    await pumpWebApp(t, location: '/ayarlar');
    final app = t.getTopLeft(find.text('Uygulama'));
    final records = t.getTopLeft(find.text('Kayıtlar'));
    final wallet = t.getTopLeft(find.text('Cüzdan').last);
    expect(records.dy, app.dy);
    expect(records.dx - app.dx, greaterThanOrEqualTo(340));
    expect(wallet.dx, app.dx);
    expect(wallet.dy, greaterThan(app.dy));
  });

  testWidgets('one column when 340 does not fit twice', (t) async {
    await pumpWebApp(t, location: '/ayarlar', size: const Size(800, 900));
    expect(
      t.getTopLeft(find.text('Kayıtlar')).dy,
      greaterThan(t.getTopLeft(find.text('Uygulama')).dy),
    );
  });

  for (final width in [720.0, 900.0, 1100.0]) {
    testWidgets('no overflow at $width with scale 1.6', (t) async {
      await pumpWebApp(
        t,
        location: '/ayarlar',
        size: Size(width, 1600),
        textScale: 1.6,
      );
      expect(t.takeException(), isNull);
    });
  }
}
