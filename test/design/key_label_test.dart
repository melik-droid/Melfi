import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/design/design.dart';

void main() {
  Widget wrap(Widget w) => Directionality(
    textDirection: TextDirection.ltr,
    child: Center(child: w),
  );

  testWidgets('⌘ is drawn as the Phosphor command icon, the rest as text', (
    t,
  ) async {
    await t.pumpWidget(
      wrap(const KeyLabel('⌘K', style: TextStyle(fontSize: 11))),
    );
    expect(find.byIcon(Ph.command), findsOneWidget);
    expect(find.textContaining('⌘'), findsNothing);
    expect(find.textContaining('K'), findsOneWidget);
  });

  testWidgets('labels without ⌘ are plain text', (t) async {
    await t.pumpWidget(
      wrap(const KeyLabel('G O', style: TextStyle(fontSize: 11))),
    );
    expect(find.text('G O'), findsOneWidget);
    expect(find.byIcon(Ph.command), findsNothing);
  });
}
