import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/design/design.dart';

import '../support/haptics.dart';
import '../support/host.dart';

void main() {
  testWidgets('each event has its vibration', (t) async {
    final log = recordHaptics(t);
    Haptic.values.forEach(Haptics.play);
    await t.pump();
    expect(log, [
      'lightImpact',
      'selectionClick',
      'successNotification',
      'warningNotification',
      'errorNotification',
      'lightImpact',
      'mediumImpact',
      'lightImpact',
    ]);
  });

  testWidgets('nothing vibrates when switched off', (t) async {
    final log = recordHaptics(t);
    Haptics.enabled = false;
    Haptic.values.forEach(Haptics.play);
    await t.pump();
    expect(log, isEmpty);
  });

  testWidgets('a plain button is silent', (t) async {
    final log = recordHaptics(t);
    await t.pumpWidget(host(MButton(label: 'Aç', onPressed: () {})));
    await t.tap(find.text('Aç'));
    await t.pumpAndSettle();
    expect(log, isEmpty);
  });

  testWidgets('a segment clicks only when the choice changes', (t) async {
    final log = recordHaptics(t);
    await t.pumpWidget(
      host(
        MSegmented<int>(
          segments: const [MSegment(0, 'Bir'), MSegment(1, 'İki')],
          value: 0,
          onChanged: (_) {},
        ),
      ),
    );
    await t.tap(find.text('Bir'));
    await t.pumpAndSettle();
    expect(log, isEmpty);
    await t.tap(find.text('İki'));
    await t.pumpAndSettle();
    expect(log, ['selectionClick']);
  });

  testWidgets('a switch row clicks', (t) async {
    final log = recordHaptics(t);
    await t.pumpWidget(
      host(MSwitchRow(label: 'Ayar', value: false, onChanged: (_) {})),
    );
    await t.tap(find.text('Ayar'));
    await t.pumpAndSettle();
    expect(log, ['selectionClick']);
  });

  testWidgets('toasts and undo vibrate by their meaning', (t) async {
    final log = recordHaptics(t);
    await t.pumpWidget(host(const ToastHost(child: SizedBox.expand())));
    final toast = ProviderScope.containerOf(t.element(find.byType(ToastHost)))
        .read(toastProvider.notifier);

    toast.show('Kaydedildi', onUndo: () {});
    await t.pumpAndSettle();
    await t.tap(find.text('Geri al'));
    await t.pumpAndSettle();
    toast.show('Silindi', haptic: Haptic.warning);
    toast.show('Kaydedilemedi.', haptic: Haptic.error);
    await t.pumpAndSettle();
    toast.dismiss();
    await t.pumpAndSettle();

    expect(log, [
      'successNotification',
      'lightImpact',
      'warningNotification',
      'errorNotification',
    ]);
  });

  testWidgets('dragging a sheet past the closing point bumps once', (t) async {
    final log = recordHaptics(t);
    await t.pumpWidget(
      host(
        Builder(
          builder: (context) => MButton(
            label: 'Aç',
            onPressed: () => showMelfiSheet<void>(
              context,
              SheetPage(
                title: 'Başlık',
                builder: (_) => const SizedBox(height: 300),
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Aç'));
    await t.pumpAndSettle();

    final drag = await t.startGesture(t.getCenter(find.text('Başlık')));
    for (var i = 0; i < 10; i++) {
      await drag.moveBy(const Offset(0, 25));
      await t.pump();
    }
    expect(log, ['mediumImpact']);
    await drag.up();
    await t.pumpAndSettle();
  });
}
