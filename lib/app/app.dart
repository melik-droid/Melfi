import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/platform/notification_gateway.dart';
import '../design/design.dart';
import '../features/ledger/entry_sheet.dart';
import '../features/ledger/ledger_model.dart';
import '../features/notices/notice_sync.dart';
import '../features/palette/command_palette.dart';
import '../features/recurring/recurring_model.dart';
import '../features/wallet/wallet_model.dart';
import '../features/wallet/wallet_view.dart';
import '../l10n/l10n.dart';
import 'language.dart';
import 'platform.dart';
import 'prefs.dart';
import 'router.dart';
import 'shortcuts.dart';
import 'sync_service.dart';

class MelfiApp extends ConsumerStatefulWidget {
  const MelfiApp({super.key, this.router});

  /// Supplied by tests; the app builds its own otherwise.
  final GoRouter? router;

  @override
  ConsumerState<MelfiApp> createState() => _MelfiAppState();
}

class _MelfiAppState extends ConsumerState<MelfiApp>
    with WidgetsBindingObserver {
  late final GoRouter _router = widget.router ?? buildRouter();

  late final StreamSubscription<String> _taps;

  /// Done once the first launch is over, at once for everyone else.
  final _welcomed = Completer<void>();

  /// The last notification tapped before that; it is followed after it.
  String? _waiting;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final gateway = ref.read(notificationGatewayProvider);
    _taps = gateway.taps.listen((route) {
      if (_welcomed.isCompleted) {
        unawaited(_open(route));
      } else {
        _waiting = route;
      }
    });
    if (!ref.read(prefsProvider).onboarding) _welcomed.complete();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => unawaited(_start(gateway)),
    );
  }

  /// The first launch is over: shows the app and what waited for it.
  void _endWelcome() {
    if (_welcomed.isCompleted) return;
    _router.refresh();
    _welcomed.complete();
  }

  /// What a start does once the app is there: follows the notification that
  /// started the app, else opens the keypad if asked to; then asks for the
  /// notification permission the first time.
  Future<void> _start(NotificationGateway gateway) async {
    String? route;
    try {
      route = await gateway.launchRoute();
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack, library: 'melfi'),
      );
    }
    await _welcomed.future;
    if (!mounted) return;
    route = _waiting ?? route;
    if (route != null) {
      await _open(route);
    } else if (ref.read(prefsProvider).openAddOnLaunch) {
      _openAdd();
    }
    if (mounted) await ref.read(askForNoticesProvider)();
  }

  /// Shows what a tapped notification is about. Open sheets are closed; a
  /// place that is gone leads to Özet.
  Future<void> _open(String route) async {
    final navigator = _router.routerDelegate.navigatorKey.currentState;
    if (navigator == null) return;
    navigator.popUntil((r) => r is! PopupRoute);
    ref.read(selectedMonthProvider.notifier).thisMonth();
    if (route.startsWith('card:')) {
      final id = route.substring('card:'.length);
      final wallet = await _wallet();
      if (!mounted) return;
      if (wallet.cards.any((c) => c.card.id == id)) {
        ref.read(walletViewProvider.notifier).showCard(id);
        _router.go('/cuzdan');
        return;
      }
    }
    if (route == 'budget') {
      _router.go('/butce');
      return;
    }
    _router.go('/');
    if (route == 'add') _openAdd();
  }

  /// The wallet, once it is read: a tap can arrive before that.
  Future<Wallet> _wallet() {
    final ready = ref.read(walletProvider).value;
    if (ready != null) return Future.value(ready);
    final out = Completer<Wallet>();
    late final ProviderSubscription<AsyncValue<Wallet>> sub;
    sub = ref.listenManual(walletProvider, (_, next) {
      final wallet = next.value;
      if (wallet == null || out.isCompleted) return;
      out.complete(wallet);
      sub.close();
    });
    return out.future;
  }

  /// Opens the add sheet over the page that is on screen after this frame.
  void _openAdd() {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        final context = _router.routerDelegate.navigatorKey.currentContext;
        if (context != null && context.mounted) openEntry(context);
      })
      ..ensureVisualUpdate();
  }

  @override
  void didChangeLocales(List<Locale>? locales) =>
      ref.read(deviceLocalesProvider.notifier).update(locales ?? const []);

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_taps.cancel());
    if (widget.router == null) _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Haptics.enabled = ref.watch(prefsProvider.select((p) => p.haptics));
    // Writes the recurring records that fell due, now and on each new day.
    ref.listen(generationProvider, (_, _) {});
    // Syncs while an account is linked.
    ref.listen(syncServiceProvider, (_, _) {});
    // Keeps the phone's notifications in step with the data.
    ref.listen(noticeSyncProvider, (_, _) {});
    ref.listen(seedLanguageProvider, (_, _) {});
    ref.listen(prefsProvider.select((p) => p.onboarding), (_, onboarding) {
      if (!onboarding) _endWelcome();
    });
    final web = !ref.watch(phoneProvider);
    return MaterialApp.router(
      title: 'Melfi',
      debugShowCheckedModeBanner: false,
      locale: ref.watch(localeProvider),
      supportedLocales: supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: ref.watch(prefsProvider.select((p) => p.themeMode)),
      routerConfig: _router,
      builder: (context, child) => AppShortcuts(
        router: _router,
        onPalette: openPalette,
        child: WideLayout(
          allowed: web,
          // The first launch sets the icons for its own colours; without this
          // they would stay that way in the app.
          child: StatusBarIcons(
            on: context.colors.bg,
            child: Builder(
              builder: (context) => ToastHost(
                bottomOffset: context.isWide ? 24 : 90,
                child: child!,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
