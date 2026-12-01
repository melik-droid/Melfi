import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

const _fontFamily = 'Geist';
const _fallback = ['Inter'];

ThemeData buildTheme(Brightness brightness) {
  final c = brightness == Brightness.dark
      ? MelfiColors.dark
      : MelfiColors.light;
  final scheme =
      (brightness == Brightness.dark
              ? const ColorScheme.dark()
              : const ColorScheme.light())
          .copyWith(
            primary: c.accent,
            onPrimary: c.onAccent,
            surface: c.card,
            onSurface: c.text,
            error: c.danger,
            outline: c.line,
          );
  final base = ThemeData(
    brightness: brightness,
    colorScheme: scheme,
    fontFamily: _fontFamily,
    fontFamilyFallback: _fallback,
    scaffoldBackgroundColor: c.bg,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    // Desktop browsers default to a compact density, which shrinks fields and
    // buttons below the design's sizes.
    visualDensity: VisualDensity.standard,
    extensions: [c],
  );

  TextStyle? style(TextStyle? s) => s?.copyWith(
    fontFamily: _fontFamily,
    fontFamilyFallback: _fallback,
    fontFeatures: const [FontFeature.tabularFigures()],
    color: c.text,
  );
  final t = base.textTheme;
  return base.copyWith(
    textTheme: TextTheme(
      displayLarge: style(t.displayLarge),
      displayMedium: style(t.displayMedium),
      displaySmall: style(t.displaySmall),
      headlineLarge: style(t.headlineLarge),
      headlineMedium: style(t.headlineMedium),
      headlineSmall: style(t.headlineSmall),
      titleLarge: style(t.titleLarge),
      titleMedium: style(t.titleMedium),
      titleSmall: style(t.titleSmall),
      bodyLarge: style(t.bodyLarge),
      bodyMedium: style(t.bodyMedium),
      bodySmall: style(t.bodySmall),
      labelLarge: style(t.labelLarge),
      labelMedium: style(t.labelMedium),
      labelSmall: style(t.labelSmall),
    ),
    textSelectionTheme: TextSelectionThemeData(cursorColor: c.accent),
  );
}
