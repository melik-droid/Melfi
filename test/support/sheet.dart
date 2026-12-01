import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/design/design.dart';

/// Opens [page] as a bottom sheet over an otherwise empty app.
Future<void> pumpSheet(
  WidgetTester t,
  SheetPage page, {
  required List<dynamic> overrides,
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    ProviderScope(
      overrides: [...overrides.cast()],
      child: MaterialApp(
        theme: buildTheme(Brightness.light),
        builder: (context, app) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: ToastHost(child: app!),
        ),
        home: Scaffold(
          body: Center(
            child: Builder(
              builder: (context) => MButton(
                label: 'Aç',
                onPressed: () => showMelfiSheet<void>(context, page),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await t.tap(find.text('Aç'));
  await t.pumpAndSettle();
}

/// Scrolls to [f] and taps it.
Future<void> tapOn(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

/// Types [text] into the field whose label starts with [label].
Future<void> typeInto(WidgetTester t, String label, String text) async {
  final field = find.descendant(
    of: find.byWidgetPredicate(
      (w) => w is MTextField && w.label.startsWith(label),
    ),
    matching: find.byType(TextField),
  );
  await t.ensureVisible(field);
  await t.enterText(field, text);
  await t.pump();
}
