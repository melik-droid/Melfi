import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../design/tokens.dart';

class ThemeModeNotifier extends Notifier<ThemeMode> {
  static const _prefKey = 'melfi_theme_mode';

  @override
  ThemeMode build() {
    _load();
    return ThemeMode.light;
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!ref.mounted) return;
      final saved = prefs.getString(_prefKey);
      if (saved == 'light') {
        state = ThemeMode.light;
      } else if (saved == 'dark') {
        state = ThemeMode.dark;
      } else if (saved == 'system') {
        state = ThemeMode.system;
      }
    } catch (_) {
      // SharedPreferences unavailable (e.g. unit tests without platform plugin).
    }
  }

  Future<void> setMode(ThemeMode mode) async {
    state = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, mode.name);
  }
}

final themeModeProvider =
    NotifierProvider<ThemeModeNotifier, ThemeMode>(ThemeModeNotifier.new);

class _NoTransitionsBuilder extends PageTransitionsBuilder {
  const _NoTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return child;
  }
}

const _noTransitionsTheme = PageTransitionsTheme(
  builders: {
    TargetPlatform.android: _NoTransitionsBuilder(),
    TargetPlatform.iOS: _NoTransitionsBuilder(),
    TargetPlatform.linux: _NoTransitionsBuilder(),
    TargetPlatform.macOS: _NoTransitionsBuilder(),
    TargetPlatform.windows: _NoTransitionsBuilder(),
    TargetPlatform.fuchsia: _NoTransitionsBuilder(),
  },
);

ThemeData _buildBerrakTheme({
  required Brightness brightness,
  required BerrakColors tokens,
}) {
  final baseScheme = brightness == Brightness.dark
      ? const ColorScheme.dark()
      : const ColorScheme.light();
  final scheme = baseScheme.copyWith(
    brightness: brightness,
    primary: tokens.accent,
    onPrimary: tokens.onAccent,
    primaryContainer: tokens.accentSoft,
    onPrimaryContainer: tokens.text,
    secondary: tokens.accent,
    onSecondary: tokens.onAccent,
    surface: tokens.surf,
    onSurface: tokens.text,
    onSurfaceVariant: tokens.muted,
    surfaceContainerLowest: tokens.bg,
    surfaceContainerLow: tokens.bg,
    surfaceContainer: tokens.surf,
    surfaceContainerHigh: tokens.raised,
    surfaceContainerHighest: tokens.raised,
    outline: tokens.line,
    outlineVariant: tokens.line,
    error: tokens.debt,
    onError: tokens.onAccent,
  );

  final buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(BerrakRadius.button),
  );
  final inputBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(BerrakRadius.button),
    borderSide: BorderSide(color: tokens.line),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    fontFamily: 'Geist',
    // Geist has no ₺ (U+20BA); Inter matches its metrics closely.
    fontFamilyFallback: const ['Inter'],
    scaffoldBackgroundColor: tokens.bg,
    extensions: [tokens],
    pageTransitionsTheme: _noTransitionsTheme,
    appBarTheme: AppBarTheme(
      backgroundColor: tokens.bg,
      foregroundColor: tokens.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: tokens.surf,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BerrakRadius.box),
      ),
    ),
    dividerTheme: DividerThemeData(
      color: tokens.line,
      thickness: 1,
      space: 1,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: tokens.surf,
      border: inputBorder,
      enabledBorder: inputBorder,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(BerrakRadius.button),
        borderSide: BorderSide(color: tokens.accent),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(shape: buttonShape),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: buttonShape,
        side: BorderSide(color: tokens.line),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BerrakRadius.chip),
      ),
      side: BorderSide(color: tokens.line),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: tokens.surf,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BerrakRadius.box),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: tokens.surf,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(BerrakRadius.box),
        ),
      ),
    ),
    tabBarTheme: TabBarThemeData(
      indicatorColor: tokens.accent,
      labelColor: tokens.text,
      unselectedLabelColor: tokens.muted,
      dividerColor: tokens.line,
    ),
  );
}

ThemeData buildLightTheme() => _buildBerrakTheme(
      brightness: Brightness.light,
      tokens: BerrakColors.light,
    );

ThemeData buildDarkTheme() => _buildBerrakTheme(
      brightness: Brightness.dark,
      tokens: BerrakColors.dark,
    );
