import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design/components/toast.dart';
import '../features/ledger/ledger_model.dart';
import '../features/recurring/recurring_model.dart';
import '../features/wallet/wallet_view.dart';
import 'prefs.dart';

/// To run after records changed underneath the app: rereads the preferences
/// and writes the recurring records the data is now due.
final dataRefreshProvider = Provider<Future<void> Function()>(
  (ref) => () async {
    await ref.read(prefsProvider.notifier).reload();
    ref.invalidate(generationProvider);
  },
);

/// To run after the data was replaced as a whole: forgets what pointed at
/// records that may be gone, then refreshes as [dataRefreshProvider] does. Safe
/// to keep past the widget that read it.
final dataResetProvider = Provider<Future<void> Function()>(
  (ref) => () async {
    ref.read(toastProvider.notifier).dropUndo();
    ref.read(walletViewProvider.notifier).select(null);
    ref.read(selectedMonthProvider.notifier).thisMonth();
    await ref.read(dataRefreshProvider)();
  },
);
