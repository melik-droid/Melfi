import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/account.dart';
import '../../app/language.dart';
import '../../app/prefs.dart';
import '../../app/sync_service.dart';
import '../../app/today.dart';
import '../../data/db/providers.dart';
import '../../data/sync/record_codec.dart';
import '../../data/sync/sync_server.dart';
import '../../design/design.dart';
import '../../l10n/l10n.dart';
import '../wallet/wallet_ui.dart';
import 'overwritten_text.dart';

/// A version that lost, and what its record says on this device now.
typedef OverwrittenRow = ({
  OverwrittenVersion version,
  Map<String, Object?> record,
});

/// The versions that lost a conflict in the account, without those that are
/// back. Asked for when a page that shows them opens, after a run that brought
/// changes and once the connection is back. An error means that they are not
/// known.
final overwrittenProvider = FutureProvider.autoDispose<List<OverwrittenRow>>(
  (ref) async {
    ref.watch(syncArrivalsProvider);
    ref.watch(accountProvider);
    ref.listen(
      syncServiceProvider.select((s) => s.phase == SyncPhase.offline),
      (was, offline) {
        if (was == true && !offline) ref.invalidateSelf();
      },
    );
    final account = ref.watch(accountSwitchProvider);
    if (account == null) return const [];
    return [
      for (final version in await account.overwritten())
        if (await account.now(version) case (:final record, back: false))
          (version: version, record: record),
    ];
  },
  // The three above are when an answer can have changed.
  retry: (_, _) => null,
);

/// What the records are called that a version can point at. Read again with
/// every list.
final _namesProvider = FutureProvider.autoDispose((ref) {
  ref.watch(overwrittenProvider);
  return RecordCodec(ref.watch(databaseProvider)).names();
});

/// The versions that lost a conflict, to bring back.
SheetPage overwrittenPage() => SheetPage(
  titleOf: (l10n) => l10n.overwrittenTitle,
  builder: (_) => const _Overwritten(),
);

class _Overwritten extends ConsumerStatefulWidget {
  const _Overwritten();

  @override
  ConsumerState<_Overwritten> createState() => _OverwrittenState();
}

class _OverwrittenState extends ConsumerState<_Overwritten> {
  /// Brought back here. The list may still have them until it is read again.
  final _back = <String>{};

  /// The rows drawn last. They stay as the page leaves.
  List<OverwrittenRow> _rows = const [];

  bool _bringing = false;
  bool _left = false;

  Future<void> _bringBack(OverwrittenVersion version) async {
    if (_bringing || _back.contains(version.id)) return;
    _bringing = true;
    // The page may be gone when it is done.
    final container = ProviderScope.containerOf(context);
    final toast = ref.read(toastProvider.notifier);
    final l10n = ref.read(l10nProvider);
    try {
      await ref.read(accountSwitchProvider)!.bringBack(version);
    } catch (_) {
      toast.show(l10n.overwrittenRefused, haptic: Haptic.error);
      return;
    } finally {
      _bringing = false;
    }
    toast.show(l10n.overwrittenBroughtBack);
    container.invalidate(overwrittenProvider);
    if (mounted) setState(() => _back.add(version.id));
  }

  /// Goes back once nothing is left, unless the user is already doing so.
  void _leave() {
    if (_left || !mounted) return;
    final onTop =
        TickerMode.getValuesNotifier(context).value.enabled &&
        (ModalRoute.of(context)?.isCurrent ?? false);
    if (!onTop) return;
    _left = true;
    SheetController.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final asked = ref.watch(overwrittenProvider);
    final names = ref.watch(_namesProvider);
    final prefs = ref.watch(prefsProvider);
    final today = ref.watch(todayProvider);

    final error = asked.error ?? names.error;
    // A list that was read before is good until the next one, but not without
    // the account it is from.
    final known =
        asked.hasValue && names.hasValue && asked.error is! SyncSignedOut;
    if (!known) {
      return Semantics(
        liveRegion: true,
        child: FormNote(switch (error) {
          null => l10n.overwrittenLoading,
          SyncOffline() => l10n.overwrittenOffline,
          SyncSignedOut() => l10n.overwrittenSignedOut,
          _ => l10n.overwrittenFailed,
        }),
      );
    }

    final left = [
      for (final row in asked.requireValue)
        if (!_back.contains(row.version.id)) row,
    ];
    if (left.isNotEmpty) {
      _rows = left;
    } else if (!asked.isLoading || _back.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _leave());
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.overwrittenIntro, style: walletText(context, 15)),
        const SizedBox(height: 16),
        if (_rows.isNotEmpty)
          MCard(
            padding: EdgeInsets.zero,
            child: AnimatedRows(
              items: _rows,
              keyOf: (row) => row.version.id,
              builder: (context, row, first) => Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!first)
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: context.colors.line,
                    ),
                  _Version(
                    describe(
                      l10n,
                      row.version,
                      record: row.record,
                      names: names.requireValue,
                      prefs: prefs,
                      today: today,
                    ),
                    onBringBack: () => _bringBack(row.version),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// One version: what it is of, when it lost, both sides and the way back.
class _Version extends StatelessWidget {
  const _Version(this.line, {required this.onBringBack});

  final OverwrittenLine line;
  final VoidCallback onBringBack;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final (:title, :how, :now, :before) = line;
    final words = MergeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: walletText(context, 15),
          ),
          const SizedBox(height: 2),
          Text(how, style: walletText(context, 12, color: c.muted)),
          const SizedBox(height: 2),
          Text.rich(
            TextSpan(
              text: l10n.overwrittenNow(now),
              children: [
                TextSpan(
                  text: ' · ${l10n.overwrittenBefore(before)}',
                  style: TextStyle(color: c.muted),
                ),
              ],
            ),
            style: walletText(context, 13),
          ),
        ],
      ),
    );
    final button = Pressable(
      onTap: onBringBack,
      semanticLabel: '${l10n.overwrittenBringBack}, $title',
      borderRadius: BorderRadius.circular(Radii.segmentThumb),
      child: Container(
        constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
        padding: const EdgeInsets.symmetric(horizontal: 2),
        // As wide as its words.
        child: Align(
          widthFactor: 1,
          heightFactor: 1,
          child: Text(
            l10n.overwrittenBringBack,
            style: walletText(
              context,
              14,
              weight: FontWeight.w600,
              color: c.accent,
            ),
          ),
        ),
      ),
    );
    // Large letters leave no room beside each other.
    final large = MediaQuery.textScalerOf(context).scale(14) > 14 * 1.4;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: large
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [words, button],
            )
          : Row(
              children: [
                Expanded(child: words),
                const SizedBox(width: 12),
                button,
              ],
            ),
    );
  }
}
