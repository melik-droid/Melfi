import 'package:drift/drift.dart' show TableUpdateQuery;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../data/db/providers.dart';
import '../data/db/seed.dart';
import '../data/sync/sync_store.dart';
import 'prefs.dart';

/// Which language the user asked for.
enum AppLanguage {
  /// Follow the device; Turkish if it is set to Turkish, English otherwise.
  system,
  tr,
  en,
}

/// The locale for [choice] on a device whose languages are [device], best
/// first. Only Turkish and English exist, so every other language gets English.
Locale resolveLocale(AppLanguage choice, List<Locale> device) =>
    switch (choice) {
      AppLanguage.tr => const Locale('tr'),
      AppLanguage.en => const Locale('en'),
      AppLanguage.system => _fromDevice(device),
    };

Locale _fromDevice(List<Locale> device) {
  for (final locale in device) {
    if (supportedLocales.any((l) => l.languageCode == locale.languageCode)) {
      return Locale(locale.languageCode);
    }
  }
  return const Locale('en');
}

/// The device's languages now. Read through the binding so a test can set them.
List<Locale> currentDeviceLocales() =>
    WidgetsBinding.instance.platformDispatcher.locales;

/// The device's languages, kept up to date by the app.
class DeviceLocalesNotifier extends Notifier<List<Locale>> {
  @override
  List<Locale> build() => currentDeviceLocales();

  void update(List<Locale> locales) => state = locales;
}

final deviceLocalesProvider =
    NotifierProvider<DeviceLocalesNotifier, List<Locale>>(
      DeviceLocalesNotifier.new,
    );

/// The language the interface is in now.
final localeProvider = Provider<Locale>(
  (ref) => resolveLocale(
    ref.watch(prefsProvider.select((p) => p.language)),
    ref.watch(deviceLocalesProvider),
  ),
);

/// The strings for [localeProvider], for code that has no [BuildContext].
final l10nProvider = Provider<AppLocalizations>(
  (ref) => l10nFor(ref.watch(localeProvider)),
);

/// Puts the starter categories and the cash account into the language of the
/// app, when the user has not renamed them. Runs at launch, whenever the
/// language changes and when the account is unlinked. While one is linked the
/// names are the account's, shared with devices that may use another language.
final seedLanguageProvider = FutureProvider<void>((ref) async {
  final db = ref.watch(databaseProvider);
  final sync = ref.watch(syncStoreProvider);
  final language = ref.watch(localeProvider).languageCode;
  final account = sync.account();
  // Not a query stream: closing one leaves a timer behind in widget tests.
  final changes = db
      .tableUpdates(TableUpdateQuery.onTable(db.syncState))
      .listen((_) async {
        // The table also holds what is not the account. Renaming on those
        // writes could take a name that an undo is about to put back.
        final changed = await sync.account() != await account;
        if (changed && ref.mounted) ref.invalidateSelf();
      });
  ref.onDispose(changes.cancel);
  if (await account != null) return;
  await localizeSeed(db, language);
});
