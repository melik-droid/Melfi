import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/data_reset.dart';
import '../../core/format/dates.dart';
import '../../data/db/providers.dart';
import '../../data/platform/file_gateway.dart';
import '../../data/repos/backup_repo.dart';
import '../../design/design.dart';
import '../../domain/csv.dart';
import '../ledger/ledger_model.dart';
import '../wallet/wallet_ui.dart';
import 'setting_row.dart';

/// Taking the data out, putting a backup back and starting over.
SheetPage dataPage() =>
    SheetPage(title: 'Verilerim', builder: (_) => const _Data());

String _why(Object error) => switch (error) {
  BackupException(problem: BackupProblem.notBackup) =>
    'Bu dosya Melfi yedeği değil.',
  BackupException(problem: BackupProblem.newer) =>
    'Bu yedek daha yeni bir sürümden.',
  BackupException(problem: BackupProblem.broken) =>
    'Yedek bozuk; hiçbir şey değişmedi.',
  _ => 'Geri yüklenemedi.',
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
    final name = 'melfi-hareketler-${_today()}.csv';
    return _run((toast) async {
      if (await files.save(name, utf8.encode(csv))) {
        toast.show('CSV kaydedildi');
      }
    }, failed: (_) => 'Kaydedilemedi.');
  }

  Future<void> _backup() {
    final backup = ref.read(backupRepoProvider);
    final files = ref.read(fileGatewayProvider);
    final name = backupFileName(ref.read(clockProvider)());
    return _run((toast) async {
      if (await files.save(name, await backup.export())) {
        toast.show('Yedek kaydedildi');
      }
    }, failed: (_) => 'Kaydedilemedi.');
  }

  Future<void> _pick() {
    final backup = ref.read(backupRepoProvider);
    final files = ref.read(fileGatewayProvider);
    return _run((_) async {
      final bytes = await files.pick(const ['json']);
      if (bytes == null) return;
      final file = backup.parse(bytes);
      if (mounted) setState(() => _picked = (file, bytes));
    }, failed: _why);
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

  Future<void> _restore(Uint8List bytes) => _replace(
    (backup) => backup.restore(bytes),
    done: 'Yedek geri yüklendi',
    haptic: Haptic.success,
    failed: _why,
  );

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
    _replace(
      (backup) => backup.wipe(),
      done: 'Tüm veriler silindi',
      haptic: Haptic.warning,
      failed: (_) => 'Silinemedi.',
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
            'CSV olarak dışa aktar',
            ready
                ? () => _csv(
                    movementsCsv(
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
          action('Yedek indir', _backup),
          action('Yedekten geri yükle', _pick),
        ]),
        if (picked != null) ...[
          const SizedBox(height: 10),
          Text(
            '${longDate(picked.$1.createdAt)} tarihli yedek · '
            '${picked.$1.movementCount} hareket. Şimdiki veriler bununla '
            'değişir.',
            style: walletText(context, 14),
          ),
          const SizedBox(height: 10),
          MButton(
            label: 'Geri yükle',
            onPressed: _busy ? null : () => _restore(picked.$2),
          ),
        ],
        const SizedBox(height: 16),
        SettingCard([
          action(
            _armed ? 'Silmek için tekrar dokun' : 'Tüm verileri sil',
            _delete,
            color: c.danger,
          ),
        ]),
        const SizedBox(height: 8),
        const FormNote('Önce yedek indir. Geri al yalnız birkaç saniye durur.'),
      ],
    );
  }
}
