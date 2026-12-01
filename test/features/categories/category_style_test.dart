import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/categories/category_style.dart';

import '../../support/host.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  final hi = x > y ? x : y, lo = x > y ? y : x;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  test('24 icons with Turkish labels, all distinct', () {
    expect(categoryIcons, hasLength(24));
    final names = categoryIcons.map((e) => e.$1).toSet();
    final labels = categoryIcons.map((e) => e.$2).toSet();
    final data = categoryIcons.map((e) => categoryIcon(e.$1)).toSet();
    expect(names, hasLength(24));
    expect(labels, hasLength(24));
    expect(data, hasLength(24));
    expect(categoryIcons.first, ('shopping-cart', 'Market'));
    expect(categoryIcons.last, ('plane', 'Seyahat'));
  });

  test('an unknown icon falls back to ellipsis', () {
    expect(categoryIcon('yok'), Lu.ellipsis);
    expect(categoryIcon(''), Lu.ellipsis);
  });

  testWidgets('tints keep 3:1 against surface in both themes', (t) async {
    expect(categoryColors, hasLength(8));
    for (final brightness in [Brightness.light, Brightness.dark]) {
      late BuildContext ctx;
      await t.pumpWidget(
        host(
          Builder(
            builder: (context) {
              ctx = context;
              return const SizedBox.shrink();
            },
          ),
          brightness: brightness,
        ),
      );
      final surface = ctx.colors.surface;
      for (final (color, label) in categoryColors) {
        final tint = categoryTint(color, ctx);
        expect(
          _contrast(tint, surface),
          greaterThanOrEqualTo(3.0),
          reason: '${brightness.name} $label',
        );
      }
    }
  });

  testWidgets('CategoryIcon flips colours when selected', (t) async {
    await t.pumpWidget(
      host(
        const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CategoryIcon(icon: 'coffee', color: 0xFF2D5BE3, size: 44),
            CategoryIcon(
              icon: 'coffee',
              color: 0xFF2D5BE3,
              selected: true,
              size: 44,
            ),
          ],
        ),
      ),
    );
    final icons = t.widgetList<Icon>(find.byType(Icon)).toList();
    expect(icons[0].color, const Color(0xFF2D5BE3));
    expect(icons[1].color, MelfiColors.light.bg);
  });
}
