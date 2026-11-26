import 'package:material_ui/material_ui.dart';

class BerrakColors extends ThemeExtension<BerrakColors> {
  const BerrakColors({
    required this.bg,
    required this.surf,
    required this.raised,
    required this.line,
    required this.text,
    required this.muted,
    required this.accent,
    required this.accentSoft,
    required this.onAccent,
    required this.income,
    required this.debt,
    required this.subscription,
    required this.saving,
  });

  final Color bg;
  final Color surf;
  final Color raised;
  final Color line;
  final Color text;
  final Color muted;
  final Color accent;
  final Color accentSoft;
  final Color onAccent;
  final Color income;
  final Color debt;
  final Color subscription;
  final Color saving;

  static const BerrakColors light = BerrakColors(
    bg: Color(0xFFF5F5F7),
    surf: Color(0xFFFFFFFF),
    raised: Color(0xFFEFEFF3),
    line: Color(0xFFE6E6EC),
    text: Color(0xFF0E0E12),
    muted: Color(0xFF6C6C78),
    accent: Color(0xFF4B3FF2),
    accentSoft: Color(0xFFECEBFE),
    onAccent: Color(0xFFFFFFFF),
    income: Color(0xFF12A05E),
    debt: Color(0xFFE5484D),
    subscription: Color(0xFFD98300),
    saving: Color(0xFF0B8BD1),
  );

  static const BerrakColors dark = BerrakColors(
    bg: Color(0xFF101014),
    surf: Color(0xFF1A1A20),
    raised: Color(0xFF24242B),
    line: Color(0xFF2A2A33),
    text: Color(0xFFF3F3F6),
    muted: Color(0xFF8F8F9B),
    accent: Color(0xFF8E87FF),
    accentSoft: Color(0xFF25234A),
    onAccent: Color(0xFF0E0E12),
    income: Color(0xFF3DD68C),
    debt: Color(0xFFFF6B6F),
    subscription: Color(0xFFFFB224),
    saving: Color(0xFF4CC2FF),
  );

  @override
  BerrakColors copyWith({
    Color? bg,
    Color? surf,
    Color? raised,
    Color? line,
    Color? text,
    Color? muted,
    Color? accent,
    Color? accentSoft,
    Color? onAccent,
    Color? income,
    Color? debt,
    Color? subscription,
    Color? saving,
  }) {
    return BerrakColors(
      bg: bg ?? this.bg,
      surf: surf ?? this.surf,
      raised: raised ?? this.raised,
      line: line ?? this.line,
      text: text ?? this.text,
      muted: muted ?? this.muted,
      accent: accent ?? this.accent,
      accentSoft: accentSoft ?? this.accentSoft,
      onAccent: onAccent ?? this.onAccent,
      income: income ?? this.income,
      debt: debt ?? this.debt,
      subscription: subscription ?? this.subscription,
      saving: saving ?? this.saving,
    );
  }

  @override
  BerrakColors lerp(covariant ThemeExtension<BerrakColors>? other, double t) {
    if (other is! BerrakColors) {
      return this;
    }
    return BerrakColors(
      bg: Color.lerp(bg, other.bg, t)!,
      surf: Color.lerp(surf, other.surf, t)!,
      raised: Color.lerp(raised, other.raised, t)!,
      line: Color.lerp(line, other.line, t)!,
      text: Color.lerp(text, other.text, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      income: Color.lerp(income, other.income, t)!,
      debt: Color.lerp(debt, other.debt, t)!,
      subscription: Color.lerp(subscription, other.subscription, t)!,
      saving: Color.lerp(saving, other.saving, t)!,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BerrakColors &&
          runtimeType == other.runtimeType &&
          bg == other.bg &&
          surf == other.surf &&
          raised == other.raised &&
          line == other.line &&
          text == other.text &&
          muted == other.muted &&
          accent == other.accent &&
          accentSoft == other.accentSoft &&
          onAccent == other.onAccent &&
          income == other.income &&
          debt == other.debt &&
          subscription == other.subscription &&
          saving == other.saving;

  @override
  int get hashCode => Object.hash(
    bg,
    surf,
    raised,
    line,
    text,
    muted,
    accent,
    accentSoft,
    onAccent,
    income,
    debt,
    subscription,
    saving,
  );
}

extension BerrakContext on BuildContext {
  BerrakColors get berrak {
    final theme = Theme.of(this);
    return theme.extension<BerrakColors>() ??
        (theme.brightness == Brightness.dark
            ? BerrakColors.dark
            : BerrakColors.light);
  }
}

abstract final class BerrakMotion {
  static const Duration press = Duration(milliseconds: 120);
  static const Duration sheet = Duration(milliseconds: 380);
  static const Duration chart = Duration(milliseconds: 700);
  static const Cubic easeOut = Cubic(0.23, 1, 0.32, 1);
  static const Cubic drawer = Cubic(0.32, 0.72, 0, 1);

  static Duration of(BuildContext c, Duration d) =>
      MediaQuery.disableAnimationsOf(c) ? Duration.zero : d;
}

abstract final class BerrakRadius {
  static const double box = 20;
  static const double button = 14;
  static const double chip = 999;
}

abstract final class BerrakBreakpoints {
  static const double wide = 840.0;
  static const double sidebar = 232.0;
}
