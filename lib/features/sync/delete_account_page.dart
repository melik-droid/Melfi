import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/account.dart';
import '../../app/language.dart';
import '../../app/platform.dart';
import '../../data/sync/sync_server.dart';
import '../../design/design.dart';
import '../../l10n/l10n.dart';
import '../wallet/wallet_ui.dart';
import 'sync_text.dart';

/// Asks once more before the account goes. Opened from the sync page, which it
/// leaves together with itself.
SheetPage deleteAccountPage() => SheetPage(
  titleOf: (l10n) => l10n.deleteAccountTitle,
  builder: (_) => const _DeleteAccount(),
);

/// The one deletion that may be under way. It outlives the page.
class _Deletion {
  _Deletion(this._ref);

  final Ref _ref;

  /// Ends with what went wrong, or null.
  Future<Object?>? running;

  /// Which page tells how it ends: the one opened last.
  Object? teller;

  Future<Object?> start() => running ??= _delete();

  Future<Object?> _delete() async {
    try {
      await _ref.read(accountProvider.notifier).deleteAccount();
      return null;
    } catch (error) {
      return error;
    } finally {
      running = null;
    }
  }
}

final _deletionProvider = Provider<_Deletion>(_Deletion.new);

/// What was in the way. [said] is whether it follows a sentence that says that
/// the account was not deleted.
String _why(AppLocalizations l10n, Object problem, {bool said = false}) =>
    switch (problem) {
      SyncOffline() => l10n.deleteAccountOffline,
      SyncSignedOut() => l10n.deleteAccountSignedOut,
      _ => said ? l10n.deleteAccountLater : l10n.deleteAccountFailed,
    };

class _DeleteAccount extends ConsumerStatefulWidget {
  const _DeleteAccount();

  @override
  ConsumerState<_DeleteAccount> createState() => _DeleteAccountState();
}

class _DeleteAccountState extends ConsumerState<_DeleteAccount> {
  late final _Deletion _deletion = ref.read(_deletionProvider);
  bool _busy = false;
  Object? _problem;

  @override
  void initState() {
    super.initState();
    if (_deletion.running case final running?) {
      _busy = true;
      unawaited(_follow(running));
    }
  }

  /// Whether the user is looking at this page, not at one before it.
  bool get _onTop =>
      mounted &&
      TickerMode.getValuesNotifier(context).value.enabled &&
      (ModalRoute.of(context)?.isCurrent ?? false);

  void _delete() {
    // A second tap can come before the button is drawn busy.
    if (_busy) return;
    setState(() {
      _busy = true;
      _problem = null;
    });
    unawaited(_follow(_deletion.start()));
  }

  /// Waits for the deletion and tells how it ended, here or in a toast.
  Future<void> _follow(Future<Object?> running) async {
    _deletion.teller = this;
    final sheet = SheetController.of(context);
    final toast = ref.read(toastProvider.notifier);
    final l10n = ref.read(l10nProvider);
    final problem = await running;
    if (_deletion.teller != this) return;
    final onTop = _onTop;
    if (problem == null) {
      // Busy to the end, so that the page does not change as it leaves.
      if (onTop) sheet.pop(2);
      toast.show(l10n.deleteAccountDone, haptic: Haptic.warning);
    } else if (!onTop) {
      toast.show(
        l10n.deleteAccountFailedToast(_why(l10n, problem, said: true)),
        haptic: Haptic.error,
      );
    }
    if (mounted && (problem != null || !onTop)) {
      setState(() {
        _busy = false;
        _problem = problem;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final device = deviceWord(phone: ref.watch(phoneProvider));
    // Another tab can sign out, or the session end, while this is open.
    final signedIn = ref.watch(
      accountProvider.select((a) => a.state == AccountState.on),
    );
    final problem = _busy
        ? null
        : signedIn
        ? _problem
        : const SyncSignedOut();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.deleteAccountText, style: walletText(context, 15)),
        const SizedBox(height: 16),
        Text(l10n.deleteAccountStays(device), style: walletText(context, 15)),
        const SizedBox(height: 16),
        MButton(
          label: _busy ? l10n.deleteAccountRunning : l10n.deleteAccountButton,
          kind: MButtonKind.danger,
          wrap: true,
          onPressed: _busy || !signedIn ? null : _delete,
        ),
        AnimatedRows(
          items: [?problem],
          keyOf: (_) => 'problem',
          builder: (context, problem, _) => Container(
            alignment: AlignmentDirectional.centerStart,
            padding: const EdgeInsets.only(top: 8),
            child: Semantics(
              liveRegion: true,
              child: FormNote(_why(l10n, problem)),
            ),
          ),
        ),
        const SizedBox(height: 16),
        MButton(
          label: l10n.deleteAccountKeep,
          kind: MButtonKind.outline,
          onPressed: _busy ? null : SheetController.of(context).pop,
        ),
      ],
    );
  }
}
