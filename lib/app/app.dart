import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../design/design.dart';
import '../features/ledger/entry_sheet.dart';
import '../features/recurring/recurring_model.dart';
import 'prefs.dart';
import 'router.dart';

class MelfiApp extends ConsumerStatefulWidget {
  const MelfiApp({super.key, this.router});

  /// Supplied by tests; the app builds its own otherwise.
  final GoRouter? router;

  @override
  ConsumerState<MelfiApp> createState() => _MelfiAppState();
}

class _MelfiAppState extends ConsumerState<MelfiApp> {
  late final GoRouter _router = widget.router ?? buildRouter();

  @override
  void initState() {
    super.initState();
    if (!ref.read(prefsProvider).openAddOnLaunch) return;
    // Once per start, as soon as there is a page to open the sheet over.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = _router.routerDelegate.navigatorKey.currentContext;
      if (context != null && context.mounted) openEntry(context);
    });
  }

  @override
  void dispose() {
    if (widget.router == null) _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Haptics.enabled = ref.watch(prefsProvider.select((p) => p.haptics));
    // Writes the recurring records that fell due, now and on each new day.
    ref.listen(generationProvider, (_, _) {});
    return MaterialApp.router(
      title: 'Melfi',
      debugShowCheckedModeBanner: false,
      locale: const Locale('tr', 'TR'),
      supportedLocales: const [Locale('tr', 'TR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: ref.watch(prefsProvider.select((p) => p.themeMode)),
      routerConfig: _router,
      builder: (context, child) => ToastHost(child: child!),
    );
  }
}
