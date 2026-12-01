import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/design/design.dart';

import '../support/host.dart';

void main() {
  group('MButton', () {
    testWidgets('button calls onPressed once', (t) async {
      var presses = 0;
      await t.pumpWidget(
        host(MButton(label: 'Kaydet', onPressed: () => presses++)),
      );
      await t.tap(find.text('Kaydet'));
      await t.pumpAndSettle();
      expect(presses, 1);
    });

    testWidgets('disabled button does nothing and is at 0.45 opacity', (
      t,
    ) async {
      await t.pumpWidget(host(const MButton(label: 'Kaydet')));
      await t.tap(find.text('Kaydet'));
      await t.pumpAndSettle();
      final opacity = t.widget<Opacity>(
        find.ancestor(of: find.text('Kaydet'), matching: find.byType(Opacity)),
      );
      expect(opacity.opacity, 0.45);
      expect(t.takeException(), isNull);
    });

    testWidgets('buttons are at least 44 high and icon buttons 44×44', (
      t,
    ) async {
      await t.pumpWidget(
        host(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final kind in MButtonKind.values)
                MButton(label: kind.name, kind: kind, onPressed: () {}),
              MIconButton(icon: Lu.plus, label: 'Ekle', onPressed: () {}),
            ],
          ),
        ),
      );
      for (final kind in MButtonKind.values) {
        final size = t.getSize(find.widgetWithText(MButton, kind.name));
        expect(size.height, greaterThanOrEqualTo(44), reason: kind.name);
      }
      expect(t.getSize(find.byType(MIconButton)), const Size(44, 44));
      expect(find.bySemanticsLabel('Ekle'), findsOneWidget);
    });
  });

  group('Pressable', () {
    Widget target({VoidCallback? onTap}) => Pressable(
      onTap: onTap ?? () {},
      child: const SizedBox(width: 80, height: 44, child: Text('dokun')),
    );

    double scale(WidgetTester t) =>
        t.widget<AnimatedScale>(find.byType(AnimatedScale)).scale;

    testWidgets('scales to 0.97 while held', (t) async {
      await t.pumpWidget(host(target()));
      final gesture = await t.startGesture(t.getCenter(find.text('dokun')));
      await t.pump(const Duration(milliseconds: 200));
      expect(scale(t), 0.97);
      await gesture.up();
      await t.pumpAndSettle();
      expect(scale(t), 1);
    });

    testWidgets('no scale with reduce motion', (t) async {
      await t.pumpWidget(host(target(), reduceMotion: true));
      final gesture = await t.startGesture(t.getCenter(find.text('dokun')));
      await t.pump(const Duration(milliseconds: 200));
      expect(scale(t), 1);
      await gesture.up();
      await t.pumpAndSettle();
    });

    testWidgets('keyboard focus shows a ring; Enter and Space activate', (
      t,
    ) async {
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;
      addTearDown(
        () => FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.automatic,
      );
      var presses = 0;
      await t.pumpWidget(host(target(onTap: () => presses++)));
      expect(find.byKey(const Key('focusRing')), findsNothing);
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('focusRing')), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.sendKeyEvent(LogicalKeyboardKey.space);
      await t.pumpAndSettle();
      expect(presses, 2);
    });
  });

  testWidgets('switch row toggles on tap anywhere and exposes toggled state', (
    t,
  ) async {
    var value = false;
    await t.pumpWidget(
      host(
        StatefulBuilder(
          builder: (context, setState) => MSwitchRow(
            label: 'Kuruşları göster',
            sub: 'Örnek: ₺99,99',
            value: value,
            onChanged: (v) => setState(() => value = v),
          ),
        ),
      ),
    );
    expect(
      t.getSemantics(find.byType(MSwitchRow)),
      isSemantics(hasToggledState: true, isToggled: false),
    );
    await t.tap(find.text('Örnek: ₺99,99'));
    await t.pumpAndSettle();
    expect(value, isTrue);
    expect(
      t.getSemantics(find.byType(MSwitchRow)),
      isSemantics(hasToggledState: true, isToggled: true),
    );
  });

  testWidgets('text field label is announced once', (t) async {
    final semantics = t.ensureSemantics();
    await t.pumpWidget(host(const MTextField(label: 'Hesap adı')));
    expect(find.bySemanticsLabel('Hesap adı'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('text field shows label and error text', (t) async {
    String? typed;
    await t.pumpWidget(
      host(
        MTextField(
          label: 'Tutar',
          errorText: 'Tutarı kontrol et',
          onChanged: (v) => typed = v,
        ),
      ),
    );
    expect(find.text('Tutar'), findsOneWidget);
    expect(find.text('Tutarı kontrol et'), findsOneWidget);
    await t.enterText(find.byType(TextField), '450');
    expect(typed, '450');
  });

  testWidgets('compact unlabelled text field supports submit', (t) async {
    final semantics = t.ensureSemantics();
    try {
      String? submitted;
      await t.pumpWidget(
        host(
          MTextField(
            label: 'Not',
            hint: 'Not: migros',
            showLabel: false,
            compact: true,
            textInputAction: TextInputAction.done,
            onSubmitted: (v) => submitted = v,
          ),
        ),
      );
      expect(find.text('Not'), findsNothing);
      expect(t.getSemantics(find.byType(TextField)).label, 'Not\nNot: migros');
      expect(t.getSize(find.byType(TextField)).height, 42);
      await t.enterText(find.byType(TextField), 'kahve');
      await t.testTextInput.receiveAction(TextInputAction.done);
      expect(submitted, 'kahve');
    } finally {
      semantics.dispose();
    }
  });

  testWidgets(
    'compact text field draws a 42 high box on desktop and phone',
    (t) async {
      await t.pumpWidget(
        host(const MTextField(label: 'Not', showLabel: false, compact: true)),
      );
      final box = find
          .descendant(
            of: find.byType(InputDecorator),
            matching: find.byType(CustomPaint),
          )
          .first;
      expect(t.getSize(box).height, 42);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.macOS,
    }),
  );

  testWidgets('empty state hides the button without an action', (t) async {
    await t.pumpWidget(
      host(const EmptyState(message: 'Boş', actionLabel: 'Ekle')),
    );
    expect(find.text('Boş'), findsOneWidget);
    expect(find.byType(MButton), findsNothing);

    var presses = 0;
    await t.pumpWidget(
      host(
        EmptyState(
          message: 'Boş',
          actionLabel: 'Ekle',
          onAction: () => presses++,
        ),
      ),
    );
    await t.tap(find.text('Ekle'));
    await t.pumpAndSettle();
    expect(presses, 1);
  });

  testWidgets('long labels do not overflow at 320 px and text scale 1.6', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    const long = 'Çok uzun bir etiket ki satıra asla sığmayacak kadar uzun';
    await t.pumpWidget(
      host(
        SingleChildScrollView(
          child: Column(
            children: [
              MButton(label: long, icon: Lu.plus, onPressed: () {}),
              MButton(label: long, expand: false, onPressed: () {}),
              MSwitchRow(
                label: long,
                sub: long,
                value: true,
                onChanged: (_) {},
              ),
              const MTextField(label: long, hint: long, errorText: long),
              MCard(
                child: EmptyState(
                  message: long,
                  actionLabel: long,
                  onAction: () {},
                ),
              ),
            ],
          ),
        ),
        textScale: 1.6,
      ),
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
