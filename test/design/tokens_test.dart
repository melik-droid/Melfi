import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/design/theme.dart';
import 'package:melfi/design/tokens.dart';

double contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  final hi = x > y ? x : y, lo = x > y ? y : x;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  test('accent is the logo cobalt', () {
    expect(MelfiColors.light.accent, const Color(0xFF2D5BE3));
    expect(MelfiColors.dark.accent, const Color(0xFF7D9BFF));
  });

  for (final (name, c) in [
    ('light', MelfiColors.light),
    ('dark', MelfiColors.dark),
  ]) {
    test('$name text pairs reach 4.5:1', () {
      final pairs = <String, (Color, Color)>{
        'text/bg': (c.text, c.bg),
        'text/card': (c.text, c.card),
        'text/surface': (c.text, c.surface),
        'muted/bg': (c.muted, c.bg),
        'muted/card': (c.muted, c.card),
        'muted/surface': (c.muted, c.surface),
        'accent/bg': (c.accent, c.bg),
        'accent/card': (c.accent, c.card),
        'accent/accentSoft': (c.accent, c.accentSoft),
        'onAccent/accent': (c.onAccent, c.accent),
        'income/bg': (c.income, c.bg),
        'income/card': (c.income, c.card),
        'income/incomeSoft': (c.income, c.incomeSoft),
        'danger/card': (c.danger, c.card),
        'danger/dangerSoft': (c.danger, c.dangerSoft),
        'warn/card': (c.warn, c.card),
        'warn/warnSoft': (c.warn, c.warnSoft),
      };
      pairs.forEach((pair, colors) {
        expect(
          contrast(colors.$1, colors.$2),
          greaterThanOrEqualTo(4.5),
          reason: pair,
        );
      });
    });
  }

  test('theme carries the palette for its brightness', () {
    expect(
      buildTheme(Brightness.dark).extension<MelfiColors>(),
      MelfiColors.dark,
    );
    expect(
      buildTheme(Brightness.light).extension<MelfiColors>(),
      MelfiColors.light,
    );
    expect(
      buildTheme(Brightness.dark).scaffoldBackgroundColor,
      MelfiColors.dark.bg,
    );
  });

  test('text uses Geist with the Inter fallback and tabular figures', () {
    final theme = buildTheme(Brightness.light);
    for (final style in [
      theme.textTheme.bodyMedium!,
      theme.textTheme.titleLarge!,
      theme.textTheme.labelSmall!,
    ]) {
      expect(style.fontFamily, 'Geist');
      expect(style.fontFamilyFallback, contains('Inter'));
      expect(style.fontFeatures, contains(const FontFeature.tabularFigures()));
      expect(style.color, MelfiColors.light.text);
    }
  });

  test('motion values match the motion document', () {
    expect(Motion.ui, const Cubic(0.3, 0.75, 0.1, 1));
    expect(Motion.fling, const Cubic(0.25, 1, 0.5, 1));
    expect(Motion.travel, const Cubic(0.45, 0, 0.1, 1));
    expect(Motion.arrive, const Cubic(0.25, 0.8, 0.25, 1));
    expect(Motion.fold, const Duration(milliseconds: 450));
    expect(Motion.fadeIn, const Duration(milliseconds: 350));
    expect(Motion.fadeOut, const Duration(milliseconds: 250));
    expect(Motion.fadeDelay, const Duration(milliseconds: 80));
    expect(Motion.fly, const Duration(milliseconds: 500));
    expect(Motion.roll, const Duration(milliseconds: 700));
    expect(Motion.rollStagger, const Duration(milliseconds: 35));
    expect(Motion.scrub, const Duration(milliseconds: 180));
    expect(Motion.pageShift, 28);
  });

  test('intro values match the motion document', () {
    expect(Motion.intro, const Duration(milliseconds: 950));
    expect(Motion.introStagger, const Duration(milliseconds: 70));
    expect(Motion.introOffset, 16);
    expect(Motion.introScale, 0.965);
    expect(Motion.introFigureDelay, const Duration(milliseconds: 160));
    expect(Motion.barGrow, const Duration(milliseconds: 800));
    expect(Motion.barStagger, const Duration(milliseconds: 22));
    expect(Motion.lineDraw, const Duration(milliseconds: 1100));
    expect(Motion.fillStagger, const Duration(milliseconds: 60));
    expect(Motion.introWindow, const Duration(milliseconds: 3000));
  });

  test('the spring starts at rest and overshoots about 12 %', () {
    expect(Motion.spring.transform(0), 0);
    expect(Motion.spring.transform(1), 1);
    expect(Motion.spring.transform(0.319), closeTo(1.124, 0.003));
    expect(Motion.spring.transform(0.2), closeTo(0.939, 0.003));
    expect(Motion.spring.transform(0.01), lessThan(0.01));
  });

  test('bento surfaces match the design', () {
    expect(MelfiColors.light.tray, const Color(0xFFF3F4F6));
    expect(MelfiColors.dark.tray, const Color(0xFF141519));
    expect(MelfiColors.light.inner, const Color(0xFFFFFFFF));
    expect(MelfiColors.dark.inner, const Color(0xFF1E2025));
    expect(MelfiColors.light.tileLine, const Color(0x00000000));
    expect(MelfiColors.dark.tileLine, const Color(0xFF24262C));
  });
}
