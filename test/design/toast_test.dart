import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/design/design.dart';

void main() {
  late ProviderContainer container;
  ToastNotifier toast() => container.read(toastProvider.notifier);

  Future<void> pump(WidgetTester t, {bool reduceMotion = false}) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    container = ProviderContainer();
    addTearDown(container.dispose);
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(disableAnimations: reduceMotion),
            child: ToastHost(child: child!),
          ),
          home: Scaffold(
            body: Center(
              child: Builder(
                builder: (context) => MButton(
                  label: 'Aç',
                  onPressed: () => showMelfiSheet<void>(
                    context,
                    SheetPage(
                      title: 'Modal',
                      builder: (_) => const SizedBox(height: 400),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('shows the message and disappears after 4500 ms', (t) async {
    await pump(t);
    toast().show('Kaydedildi');
    await t.pump();
    await t.pump(const Duration(milliseconds: 4499));
    expect(container.read(toastProvider), isNotNull);
    expect(find.text('Geri al'), findsNothing);
    expect(find.text('Kaydedildi'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 2));
    expect(container.read(toastProvider), isNull);
    await t.pump(Motion.toast);
    await t.pump(const Duration(milliseconds: 1));
    expect(find.text('Kaydedildi'), findsNothing);
  });

  testWidgets('fading toast cannot be undone', (t) async {
    await pump(t);
    var undone = 0;
    toast().show('Silindi', onUndo: () => undone++);
    await t.pumpAndSettle();
    toast().dismiss();
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('Geri al'), findsOneWidget);
    expect(find.text('Geri al').hitTestable(), findsNothing);
    await t.tap(find.text('Geri al'), warnIfMissed: false);
    await t.pumpAndSettle();
    expect(undone, 0);
  });

  testWidgets('Geri al runs the callback once and hides the toast', (t) async {
    await pump(t);
    var undone = 0;
    toast().show('Silindi', onUndo: () => undone++);
    await t.pumpAndSettle();
    await t.tap(find.text('Geri al'));
    await t.tap(find.text('Geri al'), warnIfMissed: false);
    await t.pumpAndSettle();
    toast().undo();
    expect(undone, 1);
    expect(find.text('Silindi'), findsNothing);
  });

  testWidgets('no button without a callback', (t) async {
    await pump(t);
    toast().show('Eşitlendi');
    await t.pumpAndSettle();
    expect(find.text('Geri al'), findsNothing);
    toast().dismiss();
    await t.pumpAndSettle();
  });

  testWidgets('a new toast replaces the old one and restarts the timer', (
    t,
  ) async {
    await pump(t);
    final undone = <String>[];
    toast().show('Birinci', onUndo: () => undone.add('1'));
    await t.pump(const Duration(milliseconds: 4000));
    toast().show('İkinci', onUndo: () => undone.add('2'));
    await t.pumpAndSettle();
    expect(find.text('Birinci'), findsNothing);
    await t.pump(const Duration(milliseconds: 3000));
    expect(find.text('İkinci'), findsOneWidget);
    await t.tap(find.text('Geri al'));
    await t.pumpAndSettle();
    expect(undone, ['2']);
  });

  testWidgets('dropUndo takes away only what can be undone', (t) async {
    await pump(t);
    toast().dropUndo();
    toast().show('Eşitlendi');
    await t.pumpAndSettle();
    toast().dropUndo();
    await t.pumpAndSettle();
    expect(find.text('Eşitlendi'), findsOneWidget);
    var undone = 0;
    toast().show('Silindi', onUndo: () => undone++);
    await t.pumpAndSettle();
    toast().dropUndo();
    await t.pumpAndSettle();
    expect(find.text('Silindi'), findsNothing);
    toast().undo();
    expect(undone, 0);
  });

  testWidgets('appears above an open sheet', (t) async {
    await pump(t);
    await t.tap(find.text('Aç'));
    await t.pumpAndSettle();
    var undone = false;
    toast().show('Kaydedildi', onUndo: () => undone = true);
    await t.pumpAndSettle();
    await t.tap(find.text('Geri al'));
    await t.pumpAndSettle();
    expect(undone, isTrue);
    expect(find.byKey(const Key('sheet')), findsOneWidget);
  });

  testWidgets('is a live region', (t) async {
    await pump(t);
    toast().show('Kaydedildi');
    await t.pumpAndSettle();
    expect(
      t.getSemantics(find.text('Kaydedildi')),
      isSemantics(isLiveRegion: true),
    );
    toast().dismiss();
    await t.pumpAndSettle();
  });

  testWidgets('reduce motion only fades', (t) async {
    await pump(t, reduceMotion: true);
    toast().show('Kaydedildi');
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
    final during = t.getTopLeft(find.text('Kaydedildi')).dy;
    await t.pumpAndSettle();
    expect(t.getTopLeft(find.text('Kaydedildi')).dy, during);
    toast().dismiss();
    await t.pumpAndSettle();
  });
}
