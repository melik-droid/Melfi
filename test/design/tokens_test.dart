import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/design/tokens.dart';

void main() {
  test('light and dark tokens match the spec', () {
    expect(BerrakColors.light.bg, const Color(0xFFF5F5F7));
    expect(BerrakColors.light.surf, const Color(0xFFFFFFFF));
    expect(BerrakColors.light.raised, const Color(0xFFEFEFF3));
    expect(BerrakColors.light.line, const Color(0xFFE6E6EC));
    expect(BerrakColors.light.text, const Color(0xFF0E0E12));
    expect(BerrakColors.light.muted, const Color(0xFF6C6C78));
    expect(BerrakColors.light.accent, const Color(0xFF4B3FF2));
    expect(BerrakColors.light.accentSoft, const Color(0xFFECEBFE));
    expect(BerrakColors.light.onAccent, const Color(0xFFFFFFFF));
    expect(BerrakColors.light.income, const Color(0xFF12A05E));
    expect(BerrakColors.light.debt, const Color(0xFFE5484D));
    expect(BerrakColors.light.subscription, const Color(0xFFD98300));
    expect(BerrakColors.light.saving, const Color(0xFF0B8BD1));

    expect(BerrakColors.dark.bg, const Color(0xFF101014));
    expect(BerrakColors.dark.surf, const Color(0xFF1A1A20));
    expect(BerrakColors.dark.raised, const Color(0xFF24242B));
    expect(BerrakColors.dark.line, const Color(0xFF2A2A33));
    expect(BerrakColors.dark.text, const Color(0xFFF3F3F6));
    expect(BerrakColors.dark.muted, const Color(0xFF8F8F9B));
    expect(BerrakColors.dark.accent, const Color(0xFF8E87FF));
    expect(BerrakColors.dark.accentSoft, const Color(0xFF25234A));
    expect(BerrakColors.dark.onAccent, const Color(0xFF0E0E12));
    expect(BerrakColors.dark.income, const Color(0xFF3DD68C));
    expect(BerrakColors.dark.debt, const Color(0xFFFF6B6F));
    expect(BerrakColors.dark.subscription, const Color(0xFFFFB224));
    expect(BerrakColors.dark.saving, const Color(0xFF4CC2FF));
  });

  test('lerp at 0 and 1 returns the endpoints', () {
    expect(
      BerrakColors.light.lerp(BerrakColors.dark, 0).bg,
      BerrakColors.light.bg,
    );
    expect(
      BerrakColors.light.lerp(BerrakColors.dark, 1).bg,
      BerrakColors.dark.bg,
    );
    expect(
      BerrakColors.light.lerp(BerrakColors.dark, 0),
      BerrakColors.light,
    );
    expect(
      BerrakColors.light.lerp(BerrakColors.dark, 1),
      BerrakColors.dark,
    );
    expect(BerrakColors.light.lerp(null, 0.5), BerrakColors.light);
  });

  test('copyWith overrides specified tokens and preserves others', () {
    const customAccent = Color(0xFF112233);
    final updated = BerrakColors.light.copyWith(accent: customAccent);
    expect(updated.accent, customAccent);
    expect(updated.bg, BerrakColors.light.bg);
    expect(updated.saving, BerrakColors.light.saving);
  });

  testWidgets('context.berrak swaps between light and dark theme extensions', (
    t,
  ) async {
    late BerrakColors resolved;
    Widget buildApp(BerrakColors tokens) => MaterialApp(
      theme: ThemeData(extensions: [tokens]),
      home: Builder(
        builder: (c) {
          resolved = c.berrak;
          return const SizedBox();
        },
      ),
    );

    await t.pumpWidget(buildApp(BerrakColors.light));
    expect(resolved, BerrakColors.light);

    await t.pumpWidget(buildApp(BerrakColors.dark));
    await t.pumpAndSettle();
    expect(resolved, BerrakColors.dark);
  });

  testWidgets('BerrakMotion.of is zero when animations are disabled', (
    t,
  ) async {
    late Duration d;
    await t.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Builder(
          builder: (c) {
            d = BerrakMotion.of(c, BerrakMotion.press);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(d, Duration.zero);

    await t.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: false),
        child: Builder(
          builder: (c) {
            d = BerrakMotion.of(c, BerrakMotion.press);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(d, BerrakMotion.press);
  });

  test('motion, radius and breakpoint constants match the spec', () {
    expect(BerrakMotion.press, const Duration(milliseconds: 120));
    expect(BerrakMotion.sheet, const Duration(milliseconds: 380));
    expect(BerrakMotion.chart, const Duration(milliseconds: 700));
    expect(BerrakMotion.easeOut, const Cubic(0.23, 1, 0.32, 1));
    expect(BerrakMotion.drawer, const Cubic(0.32, 0.72, 0, 1));

    expect(BerrakRadius.box, 20);
    expect(BerrakRadius.button, 14);
    expect(BerrakRadius.chip, 999);

    expect(BerrakBreakpoints.wide, 840.0);
    expect(BerrakBreakpoints.sidebar, 232.0);
  });
}
