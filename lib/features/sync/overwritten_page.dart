import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/account.dart';
import '../../app/sync_service.dart';
import '../../data/sync/sync_server.dart';
import '../../design/design.dart';

/// The versions that lost a conflict in the account. Asked for when a page
/// that shows them opens, after a run that brought changes and once the
/// connection is back. An error means that they are not known.
final overwrittenProvider =
    FutureProvider.autoDispose<List<OverwrittenVersion>>(
      (ref) async {
        ref.watch(syncArrivalsProvider);
        ref.watch(accountProvider);
        ref.listen(
          syncServiceProvider.select((s) => s.phase == SyncPhase.offline),
          (was, offline) {
            if (was == true && !offline) ref.invalidateSelf();
          },
        );
        return await ref.watch(accountSwitchProvider)?.overwritten() ??
            const [];
      },
      // The three above are when an answer can have changed.
      retry: (_, _) => null,
    );

/// The versions that lost a conflict, to bring back.
SheetPage overwrittenPage() => SheetPage(
  titleOf: (l10n) => l10n.overwrittenTitle,
  builder: (_) => const SizedBox.shrink(),
);
