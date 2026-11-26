import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/design/design.dart';

import '_host.dart';

void main() {
  testWidgets(
    'MoneyText formats kuruş, keeps one line for large and negative values',
    (t) async {
      await t.pumpWidget(
        host(const SizedBox(width: 120, child: MoneyText(123456789))),
      );
      expect(find.text('₺1.234.567,89'), findsOneWidget);
      final textWidget = t.widget<Text>(find.byType(Text));
      expect(textWidget.maxLines, 1);
      expect(textWidget.softWrap, false);
      expect(
        textWidget.style?.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );

      await t.pumpWidget(host(const MoneyText(-45000)));
      expect(find.textContaining('-₺450'), findsOneWidget);
    },
  );

  testWidgets('MoneyText supports wholeOnly, showSign, and split hero style', (
    t,
  ) async {
    await t.pumpWidget(
      host(const MoneyText(4252528, key: ValueKey('whole'), wholeOnly: true)),
    );
    expect(find.text('₺42.525'), findsOneWidget);

    await t.pumpWidget(
      host(const MoneyText(50000, key: ValueKey('sign'), showSign: true)),
    );
    expect(find.text('+₺500,00'), findsOneWidget);

    await t.pumpWidget(
      host(
        const MoneyText(123450, key: ValueKey('split'), size: 40, split: true),
        c: BerrakColors.dark,
      ),
    );
    await t.pumpAndSettle();
    final rich = t.widget<Text>(find.byType(Text));
    final rootSpan = rich.textSpan! as TextSpan;
    expect(rootSpan.toPlainText(), '₺1.234,50');
    final children = rootSpan.children!.cast<TextSpan>();
    expect(children[0].text, '₺1.234');
    expect(children[1].text, ',50');
    expect(children[1].style?.color, BerrakColors.dark.muted);
    expect(children[1].style?.fontSize, closeTo(40 * 0.58, 0.01));
    expect(rich.maxLines, 1);
    expect(rich.softWrap, false);
  });

  testWidgets(
    'MoneyText rolls on change but jumps when animations are disabled',
    (t) async {
      await t.pumpWidget(host(const MoneyText(100000)));
      await t.pumpWidget(host(const MoneyText(50000)));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('₺500,00'), findsNothing); // mid-roll
      await t.pumpAndSettle();
      expect(find.text('₺500,00'), findsOneWidget);

      await t.pumpWidget(host(const MoneyText(100000), reduce: true));
      await t.pumpWidget(host(const MoneyText(50000), reduce: true));
      await t.pump();
      expect(find.text('₺500,00'), findsOneWidget); // instant
    },
  );

  testWidgets('Pressable scales to 0.97 while pressed and calls onTap', (
    t,
  ) async {
    var taps = 0;
    await t.pumpWidget(
      host(
        Pressable(
          onTap: () => taps++,
          semanticLabel: 'Harcama gir',
          child: const Text('x'),
        ),
      ),
    );
    final semantics = t.getSemantics(find.byType(Pressable));
    expect(semantics.label, contains('Harcama gir'));
    expect(semantics.flagsCollection.isButton, isTrue);

    final g = await t.startGesture(t.getCenter(find.text('x')));
    await t.pump(const Duration(milliseconds: 200));
    expect(t.widget<AnimatedScale>(find.byType(AnimatedScale)).scale, 0.97);
    await g.up();
    await t.pumpAndSettle();
    expect(taps, 1);
  });

  testWidgets('Pressable uses zero duration when reduced motion is enabled', (
    t,
  ) async {
    await t.pumpWidget(
      host(Pressable(onTap: () {}, child: const Text('x')), reduce: true),
    );
    final anim = t.widget<AnimatedScale>(find.byType(AnimatedScale));
    expect(anim.duration, Duration.zero);

    final g = await t.startGesture(t.getCenter(find.text('x')));
    await t.pump(const Duration(milliseconds: 120));
    expect(t.widget<AnimatedScale>(find.byType(AnimatedScale)).scale, 0.97);
    await g.up();
    await t.pump();
    expect(t.widget<AnimatedScale>(find.byType(AnimatedScale)).scale, 1.0);
  });

  testWidgets('components read dark tokens', (t) async {
    await t.pumpWidget(
      host(
        const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SurfaceBox(child: SizedBox(height: 10)),
            SectionHeader('Yaklaşanlar'),
            RowTile(title: 'Claude', subtitle: 'Abonelik'),
            Monogram('C'),
            DateCell(20, 'Ara'),
            PhIcon(Ph.house),
            MoneyText(10000),
          ],
        ),
        c: BerrakColors.dark,
      ),
    );

    final box = t.widget<DecoratedBox>(
      find.descendant(
        of: find.byType(SurfaceBox),
        matching: find.byType(DecoratedBox),
      ),
    );
    final decoration = box.decoration as BoxDecoration;
    expect(decoration.color, BerrakColors.dark.surf);
    expect(decoration.border, isNull);
    expect(decoration.boxShadow, isNull);
    expect(decoration.borderRadius, BorderRadius.circular(BerrakRadius.box));

    final sectionText = t.widget<Text>(find.text('Yaklaşanlar'));
    expect(sectionText.style?.color, BerrakColors.dark.text);

    final divider = t.widget<Divider>(find.byType(Divider));
    expect(divider.color, BerrakColors.dark.line);

    final monoBox = t.widget<Container>(
      find.descendant(
        of: find.byType(Monogram),
        matching: find.byType(Container),
      ),
    );
    expect(
      (monoBox.decoration as BoxDecoration).color,
      BerrakColors.dark.raised,
    );

    final monthText = t.widget<Text>(find.text('Ara'));
    expect(monthText.style?.color, BerrakColors.dark.muted);

    final icon = t.widget<Icon>(find.byType(Icon));
    expect(icon.color, BerrakColors.dark.text);

    final money = t.widget<Text>(find.text('₺100,00'));
    expect(money.style?.color, BerrakColors.dark.text);
  });

  testWidgets(
    'RowTile shows title, subtitle, slots, onTap and divider toggle',
    (t) async {
      var tapped = 0;
      await t.pumpWidget(
        host(
          RowTile(
            leading: const Monogram('C'),
            title: 'Claude',
            subtitle: 'Abonelik',
            amount: const MoneyText(100000),
            trailing: const PhIcon(Ph.caretRight, size: 16),
            divider: false,
            onTap: () => tapped++,
          ),
        ),
      );
      expect(find.text('Claude'), findsOneWidget);
      expect(find.text('Abonelik'), findsOneWidget);
      expect(find.text('C'), findsOneWidget);
      expect(find.text('₺1.000,00'), findsOneWidget);
      expect(find.byType(Divider), findsNothing);

      await t.tap(find.text('Claude'));
      await t.pumpAndSettle();
      expect(tapped, 1);

      await t.pumpWidget(
        host(const RowTile(title: 'HBO Max', subtitle: 'Abonelik')),
      );
      expect(find.byType(Divider), findsOneWidget);
    },
  );

  testWidgets(
    'SectionHeader, DateCell and BerrakBar render expected structure',
    (t) async {
      await t.pumpWidget(
        host(
          SizedBox(
            width: 300,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SectionHeader('Abonelikler', trailing: Text('Tümü')),
                const DateCell(5, 'Oca'),
                const BerrakBar([
                  (0.6, Color(0xFF12A05E)),
                  (0.4, Color(0xFFE5484D)),
                ]),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Abonelikler'), findsOneWidget);
      expect(find.text('Tümü'), findsOneWidget);

      final dateSize = t.getSize(find.byType(DateCell));
      expect(dateSize.width, 36);
      expect(find.text('5'), findsOneWidget);
      expect(find.text('Oca'), findsOneWidget);

      final barSize = t.getSize(find.byType(BerrakBar));
      expect(barSize.height, 6);
      expect(
        find.descendant(
          of: find.byType(BerrakBar),
          matching: find.byType(Expanded),
        ),
        findsNWidgets(2),
      );
    },
  );
}
