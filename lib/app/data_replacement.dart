/// Deleting everything, and putting a backup in its place: on this device, or
/// for the whole account.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db/database.dart';
import '../data/db/providers.dart';
import '../data/repos/auto_backups_repo.dart';
import '../data/repos/backup_repo.dart';
import '../data/sync/sync_store.dart';
import 'account.dart';
import 'data_reset.dart';
import 'sync_config.dart';
import 'sync_service.dart';

/// Where a replacement counts.
enum DataReach {
  /// Without an account: on this device.
  device,

  /// Linked but signed out: on this device, which leaves the account.
  leaving,

  /// Signed in: on every device of the account.
  account,
}

/// Whether this device is linked, signed in or not.
final _linkedProvider = StreamProvider.autoDispose<bool>(
  (ref) => ref
      .watch(syncStoreProvider)
      .watchAccount()
      .map((account) => account != null),
);

/// What to tell the user before a replacement.
final dataReachProvider = Provider.autoDispose<DataReach>((ref) {
  final linked = ref.watch(_linkedProvider).value ?? false;
  final state = ref.watch(accountProvider.select((a) => a.state));
  return state == AccountState.on
      ? DataReach.account
      : linked
      ? DataReach.leaving
      : DataReach.device;
});

/// It would count elsewhere than the user was told. Nothing was changed.
class DataReachChanged implements Exception {
  const DataReachChanged();
}

enum DataChange { wipe, restore }

/// Runs one replacement at a time and says which. It outlives the page that
/// asked for it.
class DataReplacement extends Notifier<DataChange?> {
  @override
  DataChange? build() => null;

  /// Runs [change], which may only touch the database and may run twice.
  /// Returns what undoes it, or null when a copy in the automatic backups does
  /// that. With [keepCopy] there is a copy in any case.
  ///
  /// [told] is what the user agreed to. If it is not so any more, this throws
  /// [DataReachChanged] or a `SyncException`. After any exception the records
  /// here are as before, or as the account has them.
  Future<Future<void> Function()?> run(
    DataChange what,
    Future<void> Function(BackupRepo backup) change, {
    required DataReach told,
    bool keepCopy = false,
  }) async {
    if (state != null) throw StateError('One is under way.');
    state = what;
    try {
      // Until then a session may still be on its way.
      await ref.read(sessionReadyProvider);
      if (told != DataReach.account) return await _here(change, told, keepCopy);
      await _everywhere(change);
      return null;
    } finally {
      if (ref.mounted) state = null;
    }
  }

  Future<void> _everywhere(
    Future<void> Function(BackupRepo backup) change,
  ) async {
    final switcher = ref.read(accountSwitchProvider);
    final store = ref.read(syncStoreProvider);
    final backup = ref.read(backupRepoProvider);
    if (switcher == null) throw const DataReachChanged();
    try {
      await switcher.replaceEverything(() async {
        // Unlinked by another tab, it would run here alone and without a copy.
        if (await store.account() == null) throw const DataReachChanged();
        await change(backup);
      });
    } catch (_) {
      // It synced first, which may have brought something all the same.
      if (ref.mounted) await _quietly(ref.read(dataRefreshProvider));
      rethrow;
    } finally {
      if (ref.mounted) {
        ref.read(syncArrivalsProvider.notifier).add();
        // Says how sync stands now. If only the reply to the last step was
        // lost, this brings the new records.
        unawaited(ref.read(syncServiceProvider.notifier).syncNow());
      }
    }
  }

  Future<Future<void> Function()> _here(
    Future<void> Function(BackupRepo backup) change,
    DataReach told,
    bool keepCopy,
  ) async {
    final db = ref.read(databaseProvider);
    final store = ref.read(syncStoreProvider);
    final backup = ref.read(backupRepoProvider);
    final copies = ref.read(autoBackupsRepoProvider);
    final auth = ref.read(syncAuthProvider);
    final reset = ref.read(dataResetProvider);

    // In one transaction: a device still linked would send the deletions once
    // the user is back, and one that has only left would have to ask which side
    // to keep, for nothing.
    final (before, notes, copy) = await db.transaction(() async {
      final (:account, :left) = await store.linked();
      final now = account == null
          ? DataReach.device
          : left || auth?.user?.id != account
          ? DataReach.leaving
          : DataReach.account;
      if (now != told) throw const DataReachChanged();
      final before = await backup.export();
      final list = keepCopy ? await copies.all() : const <AutoBackup>[];
      final id = keepCopy
          ? await copies.save('replaced', content: before)
          : null;
      final notes = account == null ? null : await store.notes();
      if (notes != null) await store.unlink();
      await change(backup);
      return (before, notes, id == null ? null : (id: id, list: list));
    });
    db.markTablesUpdated(db.dataTables);
    await _quietly(reset);

    return () async {
      await db.transaction(() async {
        // Linked by another tab since: these are that account's records now.
        if (await store.account() != null) throw const DataReachChanged();
        await backup.restore(before);
        // They are that account's again. Without the link the next one signed in
        // to would get them unasked, and what waited would be forgotten.
        if (notes != null) await store.putBack(notes);
        if (copy != null) await copies.putBack(copy.id, copy.list);
      });
      db.markTablesUpdated(db.dataTables);
      await _quietly(reset);
    };
  }

  /// What the screens read anew is no reason to say that the change failed. The
  /// next start reads it.
  static Future<void> _quietly(Future<void> Function() refresh) async {
    try {
      await refresh();
    } catch (_) {}
  }
}

final dataReplacementProvider = NotifierProvider<DataReplacement, DataChange?>(
  DataReplacement.new,
);
