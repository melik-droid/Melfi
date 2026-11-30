import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/db/providers.dart';

const _themeKey = 'theme_mode';
const _kurusKey = 'show_kurus';
const _hideKey = 'hide_amounts';

/// What the user chose in settings.
@immutable
class AppPrefs {
  const AppPrefs({
    this.themeMode = ThemeMode.system,
    this.showKurus = true,
    this.hideAmounts = false,
  });

  /// Reads stored settings; anything unknown keeps its default.
  factory AppPrefs.fromSettings(Map<String, String> s) {
    const defaults = AppPrefs();
    bool flag(String key, bool fallback) => switch (s[key]) {
      '1' => true,
      '0' => false,
      _ => fallback,
    };
    return AppPrefs(
      themeMode:
          ThemeMode.values.asNameMap()[s[_themeKey]] ?? defaults.themeMode,
      showKurus: flag(_kurusKey, defaults.showKurus),
      hideAmounts: flag(_hideKey, defaults.hideAmounts),
    );
  }

  final ThemeMode themeMode;
  final bool showKurus;
  final bool hideAmounts;

  AppPrefs copyWith({
    ThemeMode? themeMode,
    bool? showKurus,
    bool? hideAmounts,
  }) => AppPrefs(
    themeMode: themeMode ?? this.themeMode,
    showKurus: showKurus ?? this.showKurus,
    hideAmounts: hideAmounts ?? this.hideAmounts,
  );
}

/// The preferences at launch. Startup reads them before the first frame so a
/// dark theme never flashes light.
Future<AppPrefs> loadPrefs(
  Future<Map<String, String>> Function() read, {
  Duration timeout = const Duration(seconds: 5),
  void Function(Object error, StackTrace stack)? onError,
}) async {
  try {
    return AppPrefs.fromSettings(await read().timeout(timeout));
  } catch (error, stack) {
    // A broken or slow database must not keep the app from opening.
    onError?.call(error, stack);
    return const AppPrefs();
  }
}

final initialPrefsProvider = Provider<AppPrefs>((ref) => const AppPrefs());

class PrefsNotifier extends Notifier<AppPrefs> {
  @override
  AppPrefs build() => ref.watch(initialPrefsProvider);

  Future<void> setThemeMode(ThemeMode mode) {
    state = state.copyWith(themeMode: mode);
    return _store(_themeKey, mode.name);
  }

  Future<void> setShowKurus(bool value) {
    state = state.copyWith(showKurus: value);
    return _store(_kurusKey, value ? '1' : '0');
  }

  Future<void> setHideAmounts(bool value) {
    state = state.copyWith(hideAmounts: value);
    return _store(_hideKey, value ? '1' : '0');
  }

  Future<void> _store(String key, String value) =>
      ref.read(databaseProvider).setSetting(key, value);
}

final prefsProvider = NotifierProvider<PrefsNotifier, AppPrefs>(
  PrefsNotifier.new,
);
