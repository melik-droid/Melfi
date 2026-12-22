import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/data_reset.dart';
import '../../data/db/providers.dart';
import '../../data/platform/file_gateway.dart';
import '../../data/repos/backup_repo.dart';
import '../../design/design.dart';
import '../../domain/csv.dart';
import '../ledger/ledger_model.dart';
import '../wallet/wallet_ui.dart';
import 'setting_row.dart';
import '../../l10n/l10n.dart';
import '../../app/language.dart';

/// Taking the data out, putting a backup back and starting over.
SheetPage dataPage() =>
    SheetPage(titleOf: (l10n) => l10n.dataTitle, builder: (_) => const _Data());

String _why(AppLocalizations l10n, Object error) => switch (error) {
  BackupException(problem: BackupProblem.notBackup) => l10n.backupNotBackup,
  BackupException(problem: BackupProblem.newer) => l10n.backupNewer,
  BackupException(problem: BackupProblem.broken) => l10n.backupBroken,
  _ => l10n.backupRestoreFailed,
};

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

  /// The picked backup waiting for its confirmation.
  (Backup, Uint8List)? _picked;

  /// Runs [action]; a thrown error is said by [failed].
  Future<void> _run(
    Future<void> Function(ToastNotifier toast) action, {
    required String Function(Object error) failed,
  }) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _armed = false;
      _picked = null;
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

  Future<void> _pick() {
    final backup = ref.read(backupRepoProvider);
    final files = ref.read(fileGatewayProvider);
    final l10n = ref.read(l10nProvider);
    return _run((_) async {
      final bytes = await files.pick(const ['json']);
      if (bytes == null) return;
      final file = backup.parse(bytes);
      if (mounted) setState(() => _picked = (file, bytes));
    }, failed: (error) => _why(l10n, error));
  }

  /// Takes a snapshot, runs [change] and offers the snapshot back.
  Future<void> _replace(
    Future<void> Function(BackupRepo backup) change, {
    required String done,
    required Haptic haptic,
    required String Function(Object error) failed,
  }) {
    final backup = ref.read(backupRepoProvider);
    final reset = ref.read(dataResetProvider);
    return _run((toast) async {
      final before = await backup.export();
      await change(backup);
      undoToast(toast, done, () async {
        try {
          await backup.restore(before);
          await reset();
        } catch (_) {
          failedToast(toast);
        }
      }, haptic: haptic);
      await reset();
    }, failed: failed);
  }

  Future<void> _restore(Uint8List bytes) {
    final l10n = ref.read(l10nProvider);
    return _replace(
      (backup) => backup.restore(bytes),
      done: l10n.dataRestored,
      haptic: Haptic.success,
      failed: (error) => _why(l10n, error),
    );
  }

  void _delete() {
    if (_busy) return;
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
      (backup) => backup.wipe(language: language),
      done: l10n.dataWiped,
      haptic: Haptic.warning,
      failed: (_) => l10n.dataWipeFailed,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final picked = _picked;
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

    Widget action(String label, VoidCallback? onTap, {Color? color}) =>
        Pressable(
          insetRing: true,
          onTap: _busy ? null : onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 52),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              label,
              style: walletText(context, 15, color: color ?? c.accent),
            ),
          ),
        );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingCard([
          action(
            context.l10n.dataExportCsv,
            ready
                ? () => _csv(
                    movementsCsv(
                      context.l10n,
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
          action(context.l10n.dataBackup, _backup),
          action(context.l10n.dataRestore, _pick),
        ]),
        if (picked != null) ...[
          const SizedBox(height: 10),
          Text(
            context.l10n.dataRestoreNote(
              context.l10n.longDate(picked.$1.createdAt),
              picked.$1.movementCount,
            ),
            style: walletText(context, 14),
          ),
          const SizedBox(height: 10),
          MButton(
            label: context.l10n.dataRestoreButton,
            onPressed: _busy ? null : () => _restore(picked.$2),
          ),
        ],
        const SizedBox(height: 16),
        SettingCard([
          action(
            _armed ? context.l10n.dataTapAgain : context.l10n.dataWipe,
            _delete,
            color: c.danger,
          ),
        ]),
        const SizedBox(height: 8),
        FormNote(context.l10n.dataWipeNote),
      ],
    );
  }
}
