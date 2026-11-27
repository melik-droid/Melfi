import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/theme.dart';
import 'package:melfi/design/tokens.dart';

void main() {
  test('light theme carries Berrak tokens and Geist', () {
    final th = buildLightTheme();
    expect(th.extension<BerrakColors>(), BerrakColors.light);
    expect(th.scaffoldBackgroundColor, const Color(0xFFF5F5F7));
    expect(th.colorScheme.primary, const Color(0xFF4B3FF2));
    expect(th.colorScheme.surface, BerrakColors.light.surf);
    expect(th.colorScheme.onSurface, BerrakColors.light.text);
    expect(th.colorScheme.outline, BerrakColors.light.line);
    expect(th.colorScheme.error, BerrakColors.light.debt);
    expect(th.textTheme.bodyMedium?.fontFamily, 'Geist');
    // Geist has no ₺; Inter draws it (and any other missing glyph).
    expect(th.textTheme.bodyMedium?.fontFamilyFallback, ['Inter']);
  });

  test('dark theme carries dark tokens', () {
    final th = buildDarkTheme();
    expect(th.extension<BerrakColors>(), BerrakColors.dark);
    expect(th.colorScheme.brightness, Brightness.dark);
    expect(th.scaffoldBackgroundColor, BerrakColors.dark.bg);
    expect(th.colorScheme.primary, BerrakColors.dark.accent);
    expect(th.colorScheme.surface, BerrakColors.dark.surf);
    expect(th.colorScheme.onSurface, BerrakColors.dark.text);
    expect(th.colorScheme.outline, BerrakColors.dark.line);
    expect(th.colorScheme.error, BerrakColors.dark.debt);
    expect(th.textTheme.bodyMedium?.fontFamily, 'Geist');
    expect(th.textTheme.bodyMedium?.fontFamilyFallback, ['Inter']);
  });

  test('default theme mode is light', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(c.read(themeModeProvider), ThemeMode.light);
  });

  testWidgets('page transitions return child unchanged', (t) async {
    const child = SizedBox(key: Key('page-child'));
    final light = buildLightTheme();
    final dark = buildDarkTheme();

    await t.pumpWidget(
      MaterialApp(
        theme: light,
        home: Builder(
          builder: (context) {
            final route = MaterialPageRoute<void>(builder: (_) => child);
            for (final platform in TargetPlatform.values) {
              final lightBuilder = light.pageTransitionsTheme.builders[platform];
              final darkBuilder = dark.pageTransitionsTheme.builders[platform];
              expect(lightBuilder, isNotNull);
              expect(darkBuilder, isNotNull);
              expect(
                lightBuilder!.buildTransitions(
                  route,
                  context,
                  kAlwaysDismissedAnimation,
                  kAlwaysDismissedAnimation,
                  child,
                ),
                same(child),
              );
              expect(
                darkBuilder!.buildTransitions(
                  route,
                  context,
                  kAlwaysDismissedAnimation,
                  kAlwaysDismissedAnimation,
                  child,
                ),
                same(child),
              );
            }
            return child;
          },
        ),
      ),
    );
  });
}
