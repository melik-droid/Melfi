import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/format/money.dart';
import '../data/db/providers.dart';
import '../design/components/toast.dart';
import '../design/haptics.dart';

const _themeKey = 'theme_mode';
const _kurusKey = 'show_kurus';
const _hideKey = 'hide_amounts';
const _hapticsKey = 'haptics';

/// What the user chose in settings.
@immutable
class AppPrefs {
  const AppPrefs({
    this.themeMode = ThemeMode.system,
    this.showKurus = true,
    this.hideAmounts = false,
    this.haptics = true,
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
      haptics: flag(_hapticsKey, defaults.haptics),
    );
  }

  final ThemeMode themeMode;
  final bool showKurus;
  final bool hideAmounts;
  final bool haptics;

  AppPrefs copyWith({
    ThemeMode? themeMode,
    bool? showKurus,
    bool? hideAmounts,
    bool? haptics,
  }) => AppPrefs(
    themeMode: themeMode ?? this.themeMode,
    showKurus: showKurus ?? this.showKurus,
    hideAmounts: hideAmounts ?? this.hideAmounts,
    haptics: haptics ?? this.haptics,
  );
}

extension MoneyPrefs on AppPrefs {
  /// [kurus] formatted the way the user asked: kuruş shown or not, digits
  /// hidden or not.
  String money(int kurus, {bool plusSign = false}) => formatMoney(
    kurus,
    showKurus: showKurus,
    hidden: hideAmounts,
    plusSign: plusSign,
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

  Future<void> setThemeMode(ThemeMode mode) =>
      _change(state.copyWith(themeMode: mode), _themeKey, mode.name);

  Future<void> setShowKurus(bool value) =>
      _change(state.copyWith(showKurus: value), _kurusKey, value ? '1' : '0');

  Future<void> setHideAmounts(bool value) =>
      _change(state.copyWith(hideAmounts: value), _hideKey, value ? '1' : '0');

  Future<void> setHaptics(bool value) =>
      _change(state.copyWith(haptics: value), _hapticsKey, value ? '1' : '0');

  /// Shows [next] at once; if saving fails, goes back and says so.
  Future<void> _change(AppPrefs next, String key, String value) async {
    final previous = state;
    state = next;
    try {
      await ref.read(databaseProvider).setSetting(key, value);
    } catch (_) {
      if (!ref.mounted) return;
      state = previous;
      ref
          .read(toastProvider.notifier)
          .show('Ayar kaydedilemedi.', haptic: Haptic.error);
    }
  }
}

final prefsProvider = NotifierProvider<PrefsNotifier, AppPrefs>(
  PrefsNotifier.new,
);
