import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/account.dart';
import '../../app/platform.dart';
import '../../app/today.dart';
import '../../core/format/dates.dart';
import '../../data/db/providers.dart';
import '../../data/sync/account_switch.dart';
import '../../design/design.dart';
import '../../l10n/l10n.dart';
import '../wallet/wallet_ui.dart';
import 'sync_text.dart';

/// Asks which records stay when both sides have some. For an account without
/// any, on a device that was in another one, whether these go there too.
///
/// Nothing is chosen beforehand, not even the side with the later record: the
/// other one goes out of sight as a whole.
SheetPage keepPage(
  SignInChoice choice, {
  required VoidCallback onBack,
  required VoidCallback onGiveUp,
}) => SheetPage(
  titleOf: (l10n) =>
      asksToStartEmpty(choice) ? l10n.keepEmptyTitle : l10n.keepTitle,
  onBack: onBack,
  builder: (_) => KeepChoice(choice, onGiveUp: onGiveUp),
);

/// Whether keeping the account's side means starting without records.
bool asksToStartEmpty(SignInChoice choice) => !choice.account.own;

/// Everything below the title: the first launch has it in its panel. It follows
/// the choice by itself from [first] on.
class KeepChoice extends ConsumerStatefulWidget {
  const KeepChoice(
    this.first, {
    super.key,
    required this.onGiveUp,
    this.giveUpLabel,
  });

  final SignInChoice first;
  final VoidCallback onGiveUp;

  /// Where giving up does not lead back to the settings.
  final String? giveUpLabel;

  @override
  ConsumerState<KeepChoice> createState() => _KeepChoiceState();
}

class _KeepChoiceState extends ConsumerState<KeepChoice> {
  late SignInChoice _choice = widget.first;
  bool? _keepDevice;

  /// It is being carried out, up to and including a new look at the account.
  bool _busy = false;
  bool _givingUp = false;

  void _follow(SignInState state) {
    setState(() {
      _busy = state is! SignInChoice || state.busy;
      if (state is SignInChoice) {
        _choice = state;
        // Asked anew, about other numbers.
        if (!state.busy) _keepDevice = null;
      }
    });
  }

  void _keep() {
    final keepDevice = _keepDevice;
    if (_busy || keepDevice == null) return;
    unawaited(ref.read(signInProvider.notifier).choose(keepDevice: keepDevice));
  }

  void _giveUp() {
    // It may have to wait for the step that links.
    setState(() => _givingUp = true);
    widget.onGiveUp();
  }

  String _count(AppLocalizations l10n, SideSummary side, DateTime now) {
    final latest = side.latest;
    if (latest == null) return l10n.keepNoRecords;
    final day = dateOnly(latest) == dateOnly(now)
        ? l10n.distanceToday
        : latest.year == now.year
        ? l10n.dayAndMonth(latest)
        : l10n.longDate(latest);
    return l10n.keepSide(side.records, day);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(signInProvider, (_, state) => _follow(state));
    final l10n = context.l10n;
    final device = deviceWord(phone: ref.watch(phoneProvider));
    // "Bugün" ends at midnight.
    ref.watch(todayProvider);
    final now = ref.watch(clockProvider)();
    final empty = asksToStartEmpty(_choice);

    Widget side({required bool keepDevice}) => _Side(
      title: keepDevice
          ? l10n.keepDevice(device)
          : empty
          ? l10n.keepEmpty
          : l10n.keepAccount,
      detail: _count(l10n, keepDevice ? _choice.device : _choice.account, now),
      selected: _keepDevice == keepDevice,
      onTap: _busy ? null : () => setState(() => _keepDevice = keepDevice),
    );

    return SubmitOnEnter(
      onSubmit: _busy || _keepDevice == null ? null : _keep,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            empty ? l10n.keepEmptyText(device) : l10n.keepText(device),
            style: walletText(context, 15),
          ),
          AnimatedRows(
            items: [if (_choice.failed && !_busy) l10n.keepChanged],
            keyOf: (_) => 'changed',
            builder: (context, text, _) => Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  text,
                  style: walletText(context, 15, weight: FontWeight.w600),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          side(keepDevice: true),
          const SizedBox(height: 10),
          side(keepDevice: false),
          const SizedBox(height: 16),
          MButton(
            label: _busy
                ? l10n.signInLinking
                : switch (_keepDevice) {
                    null => l10n.keepChoose,
                    true when empty => l10n.keepMoveButton(device),
                    true => l10n.keepDeviceButton(device),
                    false when empty => l10n.keepEmptyButton,
                    false => l10n.keepAccountButton,
                  },
            wrap: true,
            onPressed: _busy || _keepDevice == null ? null : _keep,
          ),
          const SizedBox(height: 8),
          MButton(
            label: widget.giveUpLabel ?? l10n.signInGiveUp,
            kind: MButtonKind.ghost,
            wrap: true,
            onPressed: _givingUp ? null : _giveUp,
          ),
        ],
      ),
    );
  }
}

/// One of the two, with what it holds and a mark when it is chosen.
class _Side extends StatelessWidget {
  const _Side({
    required this.title,
    required this.detail,
    required this.selected,
    required this.onTap,
  });

  final String title, detail;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    const radius = BorderRadius.all(Radius.circular(Radii.card));
    final duration = context.reduceMotion ? Duration.zero : Motion.segment;
    final border = selected ? 2.0 : 1.0;
    return MergeSemantics(
      child: Semantics(
        checked: selected,
        inMutuallyExclusiveGroup: true,
        child: Pressable(
          borderRadius: radius,
          haptic: selected ? null : Haptic.select,
          onTap: onTap,
          child: AnimatedContainer(
            duration: duration,
            curve: Motion.curve,
            // The thicker line must not move what is inside.
            padding: EdgeInsets.all(15 - border),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: radius,
              border: Border.all(
                color: selected ? c.accent : c.line,
                width: border,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: walletText(context, 15, weight: FontWeight.w600),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        detail,
                        style: walletText(context, 13, color: c.muted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                AnimatedContainer(
                  duration: duration,
                  curve: Motion.curve,
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? c.accent : c.accent.withValues(alpha: 0),
                    border: Border.all(
                      color: selected ? c.accent : c.disabled,
                      width: 2,
                    ),
                  ),
                  child: selected
                      ? Icon(Lu.check, size: 14, color: c.onAccent)
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
