import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../app/today.dart';
import '../../data/repos/recurring_repo.dart';
import '../../design/design.dart';
import '../ledger/ledger_model.dart';
import '../tile_parts.dart';
import '../wallet/wallet_motion.dart';
import '../wallet/wallet_ui.dart';
import 'pending_page.dart';
import '../../l10n/l10n.dart';

/// What waits for a confirmation, each with its own Onayla.
class PendingTile extends ConsumerStatefulWidget {
  const PendingTile({super.key, required this.views, this.gap = 0, this.order});

  final List<MoveView> views;

  /// The space under the tile, which folds away with it.
  final double gap;
  final int? order;

  @override
  ConsumerState<PendingTile> createState() => _PendingTileState();
}

class _PendingTileState extends ConsumerState<PendingTile> {
  /// Rows whose confirmation is on its way.
  final _saving = <String>{};

  /// Rows confirmed here, gone before the list says so.
  final _done = <String>{};

  /// The last rows there were, shown while the tile folds closed.
  List<MoveView>? _kept;

  Future<void> _confirm(MoveView v) async {
    final m = v.move;
    if (_saving.contains(m.id) || _done.contains(m.id)) return;
    setState(() => _saving.add(m.id));
    final repo = ref.read(recurringRepoProvider);
    final toast = ref.read(toastProvider.notifier);
    final l10n = context.l10n;
    try {
      await repo.approve(m.id, m.amountKurus);
    } catch (_) {
      if (mounted) setState(() => _saving.remove(m.id));
      failedToast(toast);
      return;
    }
    if (mounted) {
      setState(() {
        _saving.remove(m.id);
        _done.add(m.id);
      });
    }
    undoToast(toast, l10n.pendingPostedNote(m.note ?? '—'), () async {
      await repo.reopen(m.id, m.amountKurus);
      if (mounted) setState(() => _done.remove(m.id));
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.views.isNotEmpty) _kept = widget.views;
    final shown = [
      for (final v in widget.views)
        if (!_done.contains(v.move.id)) v,
    ];
    // The last row leaving folds the whole tile closed, the space under it
    // too; while it closes it shows the rows as they were.
    final kept = _kept;
    return Unfold(
      open: shown.isNotEmpty,
      child: kept == null
          ? null
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _tile(
                  context,
                  shown.isNotEmpty
                      ? shown
                      : [
                          for (final v in kept)
                            if (!_done.contains(v.move.id)) v,
                        ],
                ),
                SizedBox(height: widget.gap),
              ],
            ),
    );
  }

  Widget _tile(BuildContext context, List<MoveView> shown) {
    final prefs = ref.watch(prefsProvider);
    final today = ref.watch(todayProvider);
    final c = context.colors;
    return Tile(
      kind: TileKind.accent,
      order: widget.order,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TileHead(context.l10n.pendingTileHead),
          const SizedBox(height: 4),
          AnimatedRows<MoveView>(
            items: shown,
            keyOf: (v) => v.move.id,
            builder: (context, v, first) {
              final m = v.move;
              return Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: MergeSemantics(
                        child: Pressable(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => openPending(context, m.id),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 44),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        v.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: walletText(
                                          context,
                                          14,
                                          weight: FontWeight.w500,
                                        ),
                                      ),
                                      Text(
                                        '${context.l10n.shortDate(m.date, today: today)} · ${v.meta}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: walletText(
                                          context,
                                          12,
                                          color: c.muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: AlignmentDirectional.centerEnd,
                                    child: Text(
                                      prefs.money(
                                        m.amountKurus,
                                        plusSign: m.kind == 'income',
                                      ),
                                      maxLines: 1,
                                      style: walletText(
                                        context,
                                        14,
                                        weight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _ConfirmButton(
                      key: Key('confirm-${m.id}'),
                      busy: _saving.contains(m.id) || _done.contains(m.id),
                      onTap: () => _confirm(v),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// `Onayla`; it fills and shows a check while the confirmation saves.
class _ConfirmButton extends StatelessWidget {
  const _ConfirmButton({super.key, required this.busy, required this.onTap});

  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final reduce = context.reduceMotion;
    const radius = BorderRadius.all(Radius.circular(10));
    return Pressable(
      borderRadius: radius,
      semanticLabel: context.l10n.pendingApprove,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: AnimatedContainer(
            duration: reduce ? Duration.zero : Motion.press,
            curve: Motion.ui,
            constraints: const BoxConstraints(minHeight: 34, minWidth: 76),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: busy ? c.accent : c.card,
              borderRadius: radius,
            ),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: AnimatedSwitcher(
                duration: reduce ? Duration.zero : Motion.fadeIn,
                child: busy
                    ? Icon(
                        Lu.check,
                        key: const ValueKey(true),
                        size: 16,
                        color: c.onAccent,
                      )
                    : Text(
                        context.l10n.pendingApprove,
                        key: const ValueKey(false),
                        style: walletText(
                          context,
                          13,
                          weight: FontWeight.w600,
                          color: c.accent,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
