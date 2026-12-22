import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/format/money.dart';
import '../data/db/database.dart';
import '../data/db/providers.dart';
import '../data/sync/sync_store.dart';
import '../design/components/toast.dart';
import '../design/haptics.dart';
import '../l10n/l10n.dart';
import 'language.dart';

const _themeKey = 'theme_mode';
const _kurusKey = 'show_kurus';
const _hideKey = 'hide_amounts';
const _hapticsKey = 'haptics';
const _languageKey = 'language';
const _budgetWarnKey = 'budget_warn_percent';
const _openAddKey = 'open_add_on_launch';
const _livelyKey = 'lively_intro';
const _eveningKey = 'notify_evening';
const _eveningHourKey = 'notify_evening_hour';
const _statementKey = 'notify_statement';
const _dueKey = 'notify_due';
const _writtenKey = 'notify_written';
const _budgetKey = 'notify_budget';

/// The hours the evening reminder can be set to.
const eveningHours = [20, 21, 22];

/// Which phone notifications the user wants.
@immutable
class NoticePrefs {
  const NoticePrefs({
    this.evening = true,
    this.eveningHour = 21,
    this.statement = true,
    this.due = true,
    this.written = false,
    this.budget = false,
  });

  factory NoticePrefs.fromSettings(Map<String, String> s) {
    const defaults = NoticePrefs();
    bool flag(String key, bool fallback) => switch (s[key]) {
      '1' => true,
      '0' => false,
      _ => fallback,
    };
    final hour = int.tryParse(s[_eveningHourKey] ?? '');
    return NoticePrefs(
      evening: flag(_eveningKey, defaults.evening),
      eveningHour: eveningHours.contains(hour) ? hour! : defaults.eveningHour,
      statement: flag(_statementKey, defaults.statement),
      due: flag(_dueKey, defaults.due),
      written: flag(_writtenKey, defaults.written),
      budget: flag(_budgetKey, defaults.budget),
    );
  }

  /// An evening reminder on a day without a record, at [eveningHour].
  final bool evening;
  final int eveningHour;

  /// Asking for the statement amount on a cut day, and the payment due.
  final bool statement, due;

  /// A recurring record falling due, and a budget limit reached.
  final bool written, budget;

  /// Anything switched on at all.
  bool get any => evening || statement || due || written || budget;

  Map<String, String> get settings {
    String flag(bool value) => value ? '1' : '0';
    return {
      _eveningKey: flag(evening),
      _eveningHourKey: '$eveningHour',
      _statementKey: flag(statement),
      _dueKey: flag(due),
      _writtenKey: flag(written),
      _budgetKey: flag(budget),
    };
  }

  NoticePrefs copyWith({
    bool? evening,
    int? eveningHour,
    bool? statement,
    bool? due,
    bool? written,
    bool? budget,
  }) => NoticePrefs(
    evening: evening ?? this.evening,
    eveningHour: eveningHour ?? this.eveningHour,
    statement: statement ?? this.statement,
    due: due ?? this.due,
    written: written ?? this.written,
    budget: budget ?? this.budget,
  );

  @override
  bool operator ==(Object other) =>
      other is NoticePrefs && mapEquals(other.settings, settings);

  @override
  int get hashCode =>
      Object.hash(evening, eveningHour, statement, due, written, budget);
}

/// What the user chose in settings.
@immutable
class AppPrefs {
  const AppPrefs({
    this.themeMode = ThemeMode.system,
    this.showKurus = true,
    this.hideAmounts = false,
    this.haptics = true,
    this.budgetWarn = 90,
    this.openAddOnLaunch = false,
    this.livelyIntro = true,
    this.language = AppLanguage.system,
    this.notices = const NoticePrefs(),
    this.onboarding = false,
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
      budgetWarn: switch (s[_budgetWarnKey]) {
        '80' => 80,
        '100' => 100,
        _ => defaults.budgetWarn,
      },
      openAddOnLaunch: flag(_openAddKey, defaults.openAddOnLaunch),
      livelyIntro: flag(_livelyKey, defaults.livelyIntro),
      language:
          AppLanguage.values.asNameMap()[s[_languageKey]] ?? defaults.language,
      notices: NoticePrefs.fromSettings(s),
      onboarding: s[onboardingKey] == 'pending',
    );
  }

  final ThemeMode themeMode;
  final bool showKurus;
  final bool hideAmounts;
  final bool haptics;

  /// The share of a budget limit, in percent, where the warning starts: 80, 90
  /// or 100.
  final int budgetWarn;

  /// Whether the app starts on the add expense sheet.
  final bool openAddOnLaunch;

  /// Whether pages open with their tiles coming in one after another; off,
  /// they only fade in.
  final bool livelyIntro;

  /// The interface language: the device's or a fixed one.
  final AppLanguage language;

  final NoticePrefs notices;

  /// Whether the first launch is still to be done. False when it could not be
  /// read: nobody is kept from their records by it.
  final bool onboarding;

  AppPrefs copyWith({
    ThemeMode? themeMode,
    bool? showKurus,
    bool? hideAmounts,
    bool? haptics,
    int? budgetWarn,
    bool? openAddOnLaunch,
    bool? livelyIntro,
    AppLanguage? language,
    NoticePrefs? notices,
    bool? onboarding,
  }) => AppPrefs(
    themeMode: themeMode ?? this.themeMode,
    showKurus: showKurus ?? this.showKurus,
    hideAmounts: hideAmounts ?? this.hideAmounts,
    haptics: haptics ?? this.haptics,
    budgetWarn: budgetWarn ?? this.budgetWarn,
    openAddOnLaunch: openAddOnLaunch ?? this.openAddOnLaunch,
    livelyIntro: livelyIntro ?? this.livelyIntro,
    language: language ?? this.language,
    notices: notices ?? this.notices,
    onboarding: onboarding ?? this.onboarding,
  );
}

extension MoneyPrefs on AppPrefs {
  /// The language the interface is in now.
  Locale get locale => resolveLocale(language, currentDeviceLocales());

  /// How numbers are written in that language.
  Numerals get numerals => Numerals.of(locale.languageCode);

  /// [kurus] formatted the way the user asked: kuruş shown or not, digits
  /// hidden or not.
  String money(int kurus, {bool plusSign = false}) => formatMoney(
    kurus,
    showKurus: showKurus,
    hidden: hideAmounts,
    plusSign: plusSign,
    numerals: numerals,
  );
}

/// The settings as a start finds them. A device in an account is past the first
/// launch, also when the app was closed right behind the link.
Future<Map<String, String>> settingsAtStart(AppDatabase db) async {
  final settings = await db.readSettings();
  if (!settings.containsKey(onboardingKey) ||
      await SyncStore(db).account() == null) {
    return settings;
  }
  try {
    await db.removeSetting(onboardingKey);
  } catch (_) {
    // The next start tries again.
  }
  return {...settings}..remove(onboardingKey);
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

  Future<void> setBudgetWarn(int percent) =>
      _change(state.copyWith(budgetWarn: percent), _budgetWarnKey, '$percent');

  Future<void> setOpenAddOnLaunch(bool value) => _change(
    state.copyWith(openAddOnLaunch: value),
    _openAddKey,
    value ? '1' : '0',
  );

  Future<void> setLivelyIntro(bool value) => _change(
    state.copyWith(livelyIntro: value),
    _livelyKey,
    value ? '1' : '0',
  );

  Future<void> setLanguage(AppLanguage language) =>
      _change(state.copyWith(language: language), _languageKey, language.name);

  Future<void> setNotices(NoticePrefs notices) =>
      _changeAll(state.copyWith(notices: notices), notices.settings);

  /// Opens the app after the first launch, which is not shown again.
  Future<void> endOnboarding() async {
    state = state.copyWith(onboarding: false);
    try {
      await ref.read(databaseProvider).removeSetting(onboardingKey);
    } catch (error, stack) {
      // Then the next start shows it again, which beats staying on it now.
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack, library: 'melfi'),
      );
    }
  }

  /// Reads the stored settings again, after the data was replaced.
  Future<void> reload() async {
    final stored = await ref.read(databaseProvider).readSettings();
    if (!ref.mounted) return;
    final next = AppPrefs.fromSettings(stored);
    // The first launch can end meanwhile, but it never starts in an open app.
    state = next.copyWith(onboarding: state.onboarding && next.onboarding);
  }

  Future<void> _change(AppPrefs next, String key, String value) =>
      _changeAll(next, {key: value});

  /// Shows [next] at once; if saving fails, goes back and says so.
  Future<void> _changeAll(AppPrefs next, Map<String, String> values) async {
    final previous = state;
    state = next;
    try {
      final db = ref.read(databaseProvider);
      await db.transaction(() async {
        for (final MapEntry(:key, :value) in values.entries) {
          await db.setSetting(key, value);
        }
      });
    } catch (_) {
      if (!ref.mounted) return;
      state = previous;
      // Not l10nProvider: it depends on this provider.
      final l10n = l10nFor(
        resolveLocale(state.language, currentDeviceLocales()),
      );
      ref
          .read(toastProvider.notifier)
          .show(l10n.settingNotSaved, haptic: Haptic.error);
    }
  }
}

final prefsProvider = NotifierProvider<PrefsNotifier, AppPrefs>(
  PrefsNotifier.new,
);
