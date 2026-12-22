import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/data_replacement.dart';
import '../../app/platform.dart';
import '../../app/sync_service.dart';
import '../../data/db/providers.dart';
import '../../data/platform/file_gateway.dart';
import '../../data/repos/auto_backups_repo.dart';
import '../../data/repos/backup_repo.dart';
import '../../data/sync/sync_server.dart';
import '../../design/design.dart';
import '../../domain/csv.dart';
import '../ledger/ledger_model.dart';
import '../sync/sync_text.dart';
import '../wallet/wallet_ui.dart';
import 'setting_row.dart';
import '../../l10n/l10n.dart';
import '../../app/language.dart';

/// Taking the data out, putting a backup back and starting over.
SheetPage dataPage() =>
    SheetPage(titleOf: (l10n) => l10n.dataTitle, builder: (_) => const _Data());

final _copiesProvider = StreamProvider.autoDispose(
  (ref) => ref.watch(autoBackupsRepoProvider).watchAll(),
);

/// Why a file or a copy cannot be used, or [failed] with its reason.
String _why(AppLocalizations l10n, Object error, {required String failed}) {
  final why = switch (error) {
    BackupException(problem: BackupProblem.notBackup) => l10n.backupNotBackup,
    BackupException(problem: BackupProblem.newer) => l10n.backupNewer,
    BackupException(problem: BackupProblem.broken) => l10n.backupBroken,
    _ => null,
  };
  if (why != null) return why;
  final reason = switch (error) {
    SyncOffline() => l10n.dataWhyOffline,
    SyncSignedOut() => l10n.dataWhySignedOut,
    AccountChanged() => l10n.dataWhyMoved,
    SyncUpdateRequired() => l10n.dataWhyUpdate,
    SyncAccountFull() => l10n.dataWhyFull,
    DataReachChanged() => l10n.dataWhySession,
    _ => null,
  };
  return reason == null ? failed : '$failed $reason';
}

/// A backup waiting for its confirmation. The bytes are at hand, so an
/// automatic copy may go from the list meanwhile. [copy] is its id there, or
/// null for a file.
typedef _Picked = ({Backup file, Uint8List bytes, String? copy});

class _Data extends ConsumerStatefulWidget {
  const _Data();

  @override
  ConsumerState<_Data> createState() => _DataState();
}

class _DataState extends ConsumerState<_Data> {
  /// One action at a time.
  bool _busy = false;

  /// A first tap on delete waits for the second.
  bool _armed = false;

  _Picked? _picked;
  final _confirmKey = GlobalKey();

  /// Also while a replacement goes on that this page did not start.
  bool get _taken => _busy || ref.read(dataReplacementProvider) != null;

  /// Runs [action]; a thrown error is said by [failed].
  Future<void> _run(
    Future<void> Function(ToastNotifier toast) action, {
    required String Function(Object error) failed,
    bool keepPicked = false,
  }) async {
    if (_taken) return;
    setState(() {
      _busy = true;
      _armed = false;
      if (!keepPicked) _picked = null;
    });
    final toast = ref.read(toastProvider.notifier);
    try {
      await action(toast);
    } catch (error) {
      toast.show(failed(error), haptic: Haptic.error);
    }
    if (mounted) setState(() => _busy = false);
  }

  String _today() {
    final now = ref.read(clockProvider)();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
  }

  Future<void> _csv(String csv) {
    final files = ref.read(fileGatewayProvider);
    final l10n = ref.read(l10nProvider);
    final name = l10n.csvFileName(_today());
    return _run((toast) async {
      if (await files.save(name, utf8.encode(csv))) {
        toast.show(l10n.dataCsvSaved);
      }
    }, failed: (_) => l10n.saveFailed);
  }

  Future<void> _backup() {
    final backup = ref.read(backupRepoProvider);
    final files = ref.read(fileGatewayProvider);
    final l10n = ref.read(l10nProvider);
    final name = backupFileName(l10n, ref.read(clockProvider)());
    return _run((toast) async {
      if (await files.save(name, await backup.export())) {
        toast.show(l10n.dataBackupSaved);
      }
    }, failed: (_) => l10n.saveFailed);
  }

  bool get _offline =>
      ref.read(dataReachProvider) == DataReach.account &&
      ref.read(syncServiceProvider).phase == SyncPhase.offline;

  /// Runs [action] unless the account cannot be reached. That it cannot is what
  /// the last run found, so this looks again.
  Future<void> _online(void Function() action) async {
    if (_taken) return;
    if (!_offline) return action();
    final toast = ref.read(toastProvider.notifier);
    final l10n = ref.read(l10nProvider);
    setState(() => _busy = true);
    await ref.read(syncServiceProvider.notifier).syncNow();
    if (!mounted) return;
    setState(() => _busy = false);
    if (!_offline) return action();
    toast.show(l10n.dataWhyOffline, haptic: Haptic.error);
  }

  Future<void> _pick() {
    final files = ref.read(fileGatewayProvider);
    return _open(() => files.pick(const ['json']));
  }

  Future<void> _pickCopy(String id) {
    final copies = ref.read(autoBackupsRepoProvider);
    return _open(() => copies.read(id), copy: id);
  }

  /// Reads a backup and asks before it is restored.
  Future<void> _open(Future<Uint8List?> Function() read, {String? copy}) {
    final backup = ref.read(backupRepoProvider);
    final l10n = ref.read(l10nProvider);
    return _run((_) async {
      final bytes = await read();
      if (bytes == null) return;
      final file = backup.parse(bytes);
      if (!mounted) return;
      setState(() => _picked = (file: file, bytes: bytes, copy: copy));
      WidgetsBinding.instance.addPostFrameCallback((_) => _showConfirm());
    }, failed: (e) => _why(l10n, e, failed: l10n.backupRestoreFailed));
  }

  /// Below the last row the question could be out of sight.
  void _showConfirm() {
    final confirm = _confirmKey.currentContext;
    if (confirm == null || !confirm.mounted) return;
    unawaited(
      Scrollable.ensureVisible(
        confirm,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        duration: confirm.reduceMotion ? Duration.zero : Motion.segment,
        curve: Motion.ui,
      ),
    );
  }

  /// Replaces everything and offers the way back: an undo, or the copy in the
  /// list, which the text for [everywhere] names.
  Future<void> _replace(
    DataChange what,
    Future<void> Function(BackupRepo backup) change, {
    required DataReach told,
    required String done,
    required String everywhere,
    required Haptic haptic,
    required String failed,
    bool keepCopy = false,
  }) {
    final replacement = ref.read(dataReplacementProvider.notifier);
    final l10n = ref.read(l10nProvider);
    return _run(
      (toast) async {
        final undo = await replacement.run(
          what,
          change,
          told: told,
          keepCopy: keepCopy,
        );
        if (mounted) setState(() => _picked = null);
        if (undo == null) {
          toast.show(everywhere, haptic: haptic);
          return;
        }
        // Not an [undoToast]: this one reads all screens anew as well, and only
        // runs without an account.
        toast.show(
          done,
          haptic: haptic,
          onUndo: () async {
            try {
              await undo();
            } catch (_) {
              failedToast(toast);
            }
          },
        );
      },
      failed: (e) => _why(l10n, e, failed: failed),
      keepPicked: true,
    );
  }

  Future<void> _restore(_Picked picked, DataReach told) {
    final l10n = ref.read(l10nProvider);
    return _replace(
      DataChange.restore,
      (backup) => backup.restore(picked.bytes),
      told: told,
      done: l10n.dataRestored,
      everywhere: l10n.dataRestoredEverywhere,
      haptic: Haptic.success,
      failed: l10n.backupRestoreFailed,
      keepCopy: picked.copy != null,
    );
  }

  void _delete(DataReach told) {
    if (_taken) return;
    if (!_armed) {
      Haptics.play(Haptic.warning);
      setState(() {
        _armed = true;
        _picked = null;
      });
      return;
    }
    final l10n = ref.read(l10nProvider);
    final language = ref.read(localeProvider).languageCode;
    _replace(
      DataChange.wipe,
      (backup) => backup.wipe(language: language),
      told: told,
      done: l10n.dataWiped,
      everywhere: l10n.dataWipedEverywhere,
      haptic: Haptic.warning,
      failed: l10n.dataWipeFailed,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final picked = _picked;
    final running = ref.watch(dataReplacementProvider);
    final busy = _busy || running != null;
    final reach = ref.watch(dataReachProvider);
    // The first tap agreed to something else.
    ref.listen(dataReachProvider, (_, _) => setState(() => _armed = false));
    // On this device alone it is done at once: a word for it would only flash.
    final shown = reach == DataReach.account ? running : null;
    final phase = ref.watch(syncServiceProvider.select((s) => s.phase));
    final offline = reach == DataReach.account && phase == SyncPhase.offline
        ? l10n.dataOffline
        : null;
    final leaves = reach == DataReach.leaving
        ? l10n.dataLeaves(deviceWord(phone: ref.watch(phoneProvider)))
        : null;
    final copies = ref.watch(_copiesProvider).value ?? const [];
    // Watched here so the records are at hand when the export is asked for.
    final moves = ref.watch(allMovesProvider).value;
    final categories = ref.watch(categoriesProvider).value;
    final names = ref.watch(namesProvider).value;
    final purchases = ref.watch(purchasesProvider).value;
    final ready =
        moves != null &&
        categories != null &&
        names != null &&
        purchases != null;

    Widget action(
      String label,
      VoidCallback? onTap, {
      String? detail,
      Color? color,
    }) => SettingAction(
      label,
      detail: detail,
      onTap: busy ? null : onTap,
      color: color,
    );

    String at(DateTime time) =>
        l10n.autoBackupAt(l10n.longDate(time), l10n.timeOfDay(time));

    List<Widget> confirm(_Picked picked) => [
      const SizedBox(height: 10),
      Column(
        key: _confirmKey,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            [
              l10n.dataRestoreNote(
                // Several copies can be of one day.
                picked.copy == null
                    ? l10n.longDate(picked.file.createdAt)
                    : at(picked.file.createdAt),
                picked.file.movementCount,
              ),
              if (reach == DataReach.account) l10n.dataEverywhere,
              ?leaves,
            ].join(' '),
            style: walletText(context, 14),
          ),
          const SizedBox(height: 10),
          MButton(
            label: shown == DataChange.restore
                ? l10n.dataRestoring
                : l10n.dataRestoreButton,
            onPressed: busy ? null : () => _restore(picked, reach),
          ),
        ],
      ),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingCard([
          action(
            l10n.dataExportCsv,
            ready
                ? () => _csv(
                    movementsCsv(
                      l10n,
                      moves,
                      names: names,
                      categories: {for (final c in categories) c.id: c},
                      purchases: purchases,
                    ),
                  )
                : null,
          ),
        ]),
        const SizedBox(height: 16),
        SettingCard([
          action(l10n.dataBackup, _backup),
          action(
            shown == DataChange.restore && picked == null
                ? l10n.dataRestoring
                : l10n.dataRestore,
            () => _online(_pick),
            detail: offline,
          ),
        ]),
        if (picked != null && picked.copy == null) ...confirm(picked),
        const SizedBox(height: 16),
        SettingCard([
          action(
            shown == DataChange.wipe
                ? l10n.dataWiping
                : _armed
                ? l10n.dataTapAgain
                : l10n.dataWipe,
            () => _online(() => _delete(reach)),
            detail: offline,
            color: c.danger,
          ),
        ]),
        const SizedBox(height: 8),
        FormNote(
          reach == DataReach.account
              ? l10n.dataWipeNoteAccount
              : [l10n.dataWipeNote, ?leaves].join(' '),
        ),
        if (copies.isNotEmpty) ...[
          const SizedBox(height: 24),
          SettingTitle(l10n.autoBackupsTitle),
          SettingCard([
            for (final copy in copies)
              action(
                l10n.autoBackupReason(copy.reason),
                () => _pickCopy(copy.id),
                detail: at(copy.createdAt),
              ),
          ]),
        ],
        if (picked != null && picked.copy != null) ...confirm(picked),
      ],
    );
  }
}
