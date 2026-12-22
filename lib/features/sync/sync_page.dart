import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/account.dart';
import '../../app/platform.dart';
import '../../app/sync_service.dart';
import '../../app/today.dart';
import '../../data/db/providers.dart';
import '../../design/design.dart';
import '../../l10n/l10n.dart';
import '../settings/setting_row.dart';
import '../wallet/wallet_ui.dart';
import 'delete_account_page.dart';
import 'overwritten_page.dart';
import 'sign_in_pages.dart';
import 'sync_text.dart';

/// How sync stands, and what can be done about the account.
SheetPage syncPage() =>
    SheetPage(titleOf: (l10n) => l10n.syncTitle, builder: (_) => const _Sync());

/// The parts below the status, which come and go with it.
enum _Part { signIn, account, actions, delete, lastSync, note }

class _Sync extends ConsumerStatefulWidget {
  const _Sync();

  @override
  ConsumerState<_Sync> createState() => _SyncState();
}

class _SyncState extends ConsumerState<_Sync> {
  /// A run the user asked for is under way.
  bool _running = false;

  /// Rebuilds when the last sync is not just now any more.
  Timer? _aging;

  @override
  void dispose() {
    _aging?.cancel();
    super.dispose();
  }

  void _age(DateTime? last, DateTime now) {
    _aging?.cancel();
    if (last == null) return;
    final passed = now.difference(last);
    if (passed.abs() >= justNow) return;
    _aging = Timer(justNow - passed, () => setState(() {}));
  }

  Future<void> _syncNow() async {
    if (_running) return;
    setState(() => _running = true);
    await ref.read(syncServiceProvider.notifier).syncNow();
    if (mounted) setState(() => _running = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sheet = SheetController.of(context);
    final (state: account, :email) = ref.watch(accountProvider);
    final sync = ref.watch(syncServiceProvider);
    final phone = ref.watch(phoneProvider);
    // "Bugün" ends at midnight.
    ref.watch(todayProvider);
    final now = ref.watch(clockProvider)();
    _age(sync.lastSync, now);

    final linked = account != AccountState.off;
    final signIn = !linked || needsSignIn(account, sync);
    final signedIn = linked && !signIn;
    final offline = signedIn && sync.phase == SyncPhase.offline;
    // Not known counts as none.
    final asked = signedIn ? ref.watch(overwrittenProvider) : null;
    final overwritten = asked == null || asked.hasError
        ? 0
        : asked.value?.length ?? 0;

    final parts = [
      if (signIn) _Part.signIn,
      if (email != null || overwritten > 0) _Part.account,
      if (linked) _Part.actions,
      // The server takes it from a session only.
      if (signedIn) _Part.delete,
      if (offline && sync.lastSync != null) _Part.lastSync,
      if (linked) _Part.note,
    ];

    Widget part(_Part part) => switch (part) {
      _Part.signIn => MButton(
        label: l10n.syncSignIn,
        onPressed: () => sheet.push(emailPage(aboveSync: true)),
      ),
      _Part.account => _Rows([
        if (email != null) ('email', _Email(email)),
        if (overwritten > 0)
          (
            'overwritten',
            SettingRow(
              label: l10n.overwrittenTitle,
              value: '$overwritten',
              onTap: () => sheet.push(overwrittenPage()),
            ),
          ),
      ]),
      _Part.actions => _Rows([
        if (signedIn && !offline)
          (
            'sync',
            SettingAction(
              _running ? l10n.syncNowRunning : l10n.syncNow,
              onTap: _running ? null : _syncNow,
            ),
          ),
        (
          'signOut',
          SettingAction(
            l10n.syncSignOut,
            onTap: ref.read(accountProvider.notifier).signOut,
          ),
        ),
      ]),
      _Part.delete => SettingCard([
        SettingAction(
          l10n.deleteAccountTitle,
          color: context.colors.danger,
          onTap: () => sheet.push(deleteAccountPage()),
        ),
      ]),
      _Part.lastSync => FormNote(lastSyncText(l10n, sync.lastSync!, now: now)),
      _Part.note => FormNote(l10n.syncNote(deviceWord(phone: phone))),
    };

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Status(syncStatusText(l10n, account, sync, now: now, phone: phone)),
        AnimatedRows(
          items: parts,
          keyOf: (p) => p,
          builder: (context, p, _) => Container(
            // A short note would sit in the middle.
            alignment: AlignmentDirectional.centerStart,
            padding: const EdgeInsets.only(top: 16),
            child: part(p),
          ),
        ),
      ],
    );
  }
}

/// A [SettingCard] whose rows, each with its key, open and close.
class _Rows extends StatelessWidget {
  const _Rows(this.rows);

  final List<(String, Widget)> rows;

  @override
  Widget build(BuildContext context) => MCard(
    padding: EdgeInsets.zero,
    child: AnimatedRows(
      items: rows,
      keyOf: (row) => row.$1,
      builder: (context, row, first) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!first)
            Divider(height: 1, thickness: 1, color: context.colors.line),
          row.$2,
        ],
      ),
    ),
  );
}

/// The state in words, with a dot in its colour. Read out when it changes.
class _Status extends StatelessWidget {
  const _Status(this.status);

  final ({String title, String detail, StatusTone tone}) status;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (:title, :detail, :tone) = status;
    return Tile(
      kind: TileKind.tray,
      padding: const EdgeInsets.all(16),
      child: MergeSemantics(
        child: Semantics(
          key: const Key('syncStatus'),
          container: true,
          liveRegion: true,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: switch (tone) {
                        StatusTone.good => c.income,
                        StatusTone.resting => c.disabled,
                        StatusTone.attention => c.warn,
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      style: walletText(context, 17, weight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(detail, style: walletText(context, 13, color: c.muted)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Whose account it is. A long address takes more lines.
class _Email extends StatelessWidget {
  const _Email(this.email);

  final String email;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.l10n.syncAccount,
            style: walletText(context, 13, color: context.colors.muted),
          ),
          const SizedBox(height: 2),
          Text(email, style: walletText(context, 15)),
        ],
      ),
    ),
  );
}
