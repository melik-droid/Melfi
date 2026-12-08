import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'layout.dart';

/// The Melfi palette. Colour carries meaning only: [accent] for the main
/// action and selection, [income] green, [danger] red, [warn] amber.
class MelfiColors extends ThemeExtension<MelfiColors> {
  const MelfiColors({
    required this.bg,
    required this.card,
    required this.surface,
    required this.line,
    required this.text,
    required this.muted,
    required this.ink2,
    required this.faint,
    required this.disabled,
    required this.accent,
    required this.onAccent,
    required this.accentSoft,
    required this.income,
    required this.incomeSoft,
    required this.danger,
    required this.dangerBar,
    required this.dangerSoft,
    required this.warn,
    required this.warnSoft,
    required this.hero,
    required this.segmentThumb,
    required this.tray,
    required this.inner,
    required this.tileLine,
  });

  final Color bg;
  final Color card;
  final Color surface;
  final Color line;
  final Color text;
  final Color muted;
  final Color ink2;
  final Color faint;
  final Color disabled;
  final Color accent;
  final Color onAccent;
  final Color accentSoft;
  final Color income;
  final Color incomeSoft;
  final Color danger;
  final Color dangerBar;
  final Color dangerSoft;
  final Color warn;
  final Color warnSoft;
  final Color hero;
  final Color segmentThumb;

  /// The grey tile that holds inner cards, and the web sidebar.
  final Color tray;

  /// A card inside a tray, and the sidebar's selected pill.
  final Color inner;

  /// The edge of a plain tile or inner card in the dark theme, where shadows
  /// do not show.
  final Color tileLine;

  static const light = MelfiColors(
    bg: Color(0xFFFCFCFD),
    card: Color(0xFFFFFFFF),
    surface: Color(0xFFF3F4F6),
    line: Color(0xFFE4E5E9),
    text: Color(0xFF16171B),
    muted: Color(0xFF62656D),
    ink2: Color(0xFF3E4048),
    faint: Color(0xFFD3D6DE),
    disabled: Color(0xFFB4B7BF),
    accent: Color(0xFF2D5BE3),
    onAccent: Color(0xFFFFFFFF),
    accentSoft: Color(0xFFE9EEFC),
    income: Color(0xFF0F7A47),
    incomeSoft: Color(0xFFE8F6EE),
    danger: Color(0xFFB4262C),
    dangerBar: Color(0xFFE5484D),
    dangerSoft: Color(0xFFFDECEC),
    warn: Color(0xFF865600),
    warnSoft: Color(0xFFFFF3D6),
    hero: Color(0xFF16171B),
    segmentThumb: Color(0xFFFFFFFF),
    tray: Color(0xFFF3F4F6),
    inner: Color(0xFFFFFFFF),
    tileLine: Color(0x00000000),
  );

  static const dark = MelfiColors(
    bg: Color(0xFF0E0F12),
    card: Color(0xFF17181C),
    surface: Color(0xFF222429),
    line: Color(0xFF2A2C33),
    text: Color(0xFFEDEEF1),
    muted: Color(0xFF9A9DA6),
    ink2: Color(0xFFC9CBD2),
    faint: Color(0xFF3C3F47),
    disabled: Color(0xFF55585F),
    accent: Color(0xFF7D9BFF),
    onAccent: Color(0xFF0E0F12),
    accentSoft: Color(0xFF1E2644),
    income: Color(0xFF3DD68C),
    incomeSoft: Color(0xFF12291E),
    danger: Color(0xFFFF8A8D),
    dangerBar: Color(0xFFFF6B6F),
    dangerSoft: Color(0xFF34191C),
    warn: Color(0xFFFFC95C),
    warnSoft: Color(0xFF33260A),
    hero: Color(0xFF22242B),
    segmentThumb: Color(0xFF35373F),
    tray: Color(0xFF141519),
    inner: Color(0xFF1E2025),
    tileLine: Color(0xFF24262C),
  );

  @override
  MelfiColors copyWith() => this;

  @override
  MelfiColors lerp(covariant MelfiColors? other, double t) {
    if (other == null) return this;
    if (t <= 0) return this;
    if (t >= 1) return other;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return MelfiColors(
      bg: mix(bg, other.bg),
      card: mix(card, other.card),
      surface: mix(surface, other.surface),
      line: mix(line, other.line),
      text: mix(text, other.text),
      muted: mix(muted, other.muted),
      ink2: mix(ink2, other.ink2),
      faint: mix(faint, other.faint),
      disabled: mix(disabled, other.disabled),
      accent: mix(accent, other.accent),
      onAccent: mix(onAccent, other.onAccent),
      accentSoft: mix(accentSoft, other.accentSoft),
      income: mix(income, other.income),
      incomeSoft: mix(incomeSoft, other.incomeSoft),
      danger: mix(danger, other.danger),
      dangerBar: mix(dangerBar, other.dangerBar),
      dangerSoft: mix(dangerSoft, other.dangerSoft),
      warn: mix(warn, other.warn),
      warnSoft: mix(warnSoft, other.warnSoft),
      hero: mix(hero, other.hero),
      segmentThumb: mix(segmentThumb, other.segmentThumb),
      tray: mix(tray, other.tray),
      inner: mix(inner, other.inner),
      tileLine: mix(tileLine, other.tileLine),
    );
  }
}

abstract final class Radii {
  static const double card = 16;
  static const double hero = 18;
  static const double button = 14;
  static const double field = 12;
  static const double sheet = 26;
  static const double segment = 12;
  static const double segmentThumb = 9;
  static const double tile = 22;
  static const double tileHalf = 20;
  static const double inner = 14;
}

abstract final class Gaps {
  /// The space between tiles.
  static double tile(BuildContext context) => context.isWide ? 12 : 10;
}

abstract final class Motion {
  static const sheet = Duration(milliseconds: 380);
  static const segment = Duration(milliseconds: 300);
  static const toast = Duration(milliseconds: 320);
  static const press = Duration(milliseconds: 120);

  /// Sheets, segmented controls and cards.
  static const Curve curve = Cubic(0.32, 0.72, 0, 1);
  static const Curve toastCurve = Cubic(0.23, 1, 0.32, 1);

  // New motion takes its values from docs/design/motion.md.

  /// A touch's answer: opening, closing, making room, changing pages.
  static const Curve ui = Cubic(0.3, 0.75, 0.1, 1);

  /// What leaves the finger: a flung row, or one going back.
  static const Curve fling = Cubic(0.25, 1, 0.5, 1);

  /// What goes from one place to another: a rolling digit.
  static const Curve travel = Cubic(0.45, 0, 0.1, 1);

  /// Something large arriving from nowhere.
  static const Curve arrive = Cubic(0.25, 0.8, 0.25, 1);

  static const fold = Duration(milliseconds: 450);
  static const fadeIn = Duration(milliseconds: 350);
  static const fadeOut = Duration(milliseconds: 250);
  static const fadeDelay = Duration(milliseconds: 80);
  static const fly = Duration(milliseconds: 500);
  static const roll = Duration(milliseconds: 700);
  static const rollStagger = Duration(milliseconds: 35);
  static const scrub = Duration(milliseconds: 180);

  /// How far an arriving sheet page slides.
  static const double pageShift = 28;

  // The intro: tiles arriving when a page opens (motion.md, "Liveliness").

  /// A tile settling into place, overshooting a little.
  static const Curve spring = SpringCurve();

  static const intro = Duration(milliseconds: 950);
  static const introStagger = Duration(milliseconds: 70);
  static const double introOffset = 16;
  static const double introScale = 0.965;
  static const introFigureDelay = Duration(milliseconds: 160);
  static const barGrow = Duration(milliseconds: 800);
  static const barStagger = Duration(milliseconds: 22);
  static const lineDraw = Duration(milliseconds: 1100);
  static const fillStagger = Duration(milliseconds: 60);

  /// The last place in an intro; later tiles come in with it.
  static const introMaxOrder = 20;

  /// How long the intro's shared clock runs: long enough for the last tile's
  /// figures and bars to settle.
  static const introWindow = Duration(milliseconds: 3000);
}

/// A damped spring (damping ratio 0.55) that starts at rest and overshoots
/// about 12 % before settling.
class SpringCurve extends Curve {
  const SpringCurve();

  static double _f(double t) =>
      1 -
      math.exp(-6.5 * t) * (math.cos(9.86 * t) + 0.659 * math.sin(9.86 * t));

  static final double _end = _f(1);

  @override
  double transformInternal(double t) => _f(t) / _end;
}

extension MelfiContext on BuildContext {
  MelfiColors get colors => Theme.of(this).extension<MelfiColors>()!;

  /// The system asks for less motion: do not translate or scale.
  bool get reduceMotion => MediaQuery.disableAnimationsOf(this);
}
