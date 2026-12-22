import 'dart:convert';
import 'dart:typed_data';

import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/repos/backup_repo.dart';

/// Records what the screens ask the backup repository to do. Each export is
/// numbered, so a test can tell which snapshot came back.
class FakeBackup implements BackupRepo {
  final calls = <String>[];
  Future<void> Function()? delay;

  /// What [parse] says about a picked file; a [problem] refuses it.
  Backup file = Backup(
    createdAt: DateTime(2026, 10, 5, 14),
    movementCount: 42,
    tables: const {},
  );
  BackupProblem? problem;

  /// Thrown by [export], [restore] and [wipe] while set.
  Object? error;
  var _exports = 0;

  Future<void> _run(String call) async {
    calls.add(call);
    await delay?.call();
    if (error case final error?) throw error;
  }

  @override
  AppDatabase get db => throw UnimplementedError();

  @override
  Future<Uint8List> export() async {
    final bytes = utf8.encode('snapshot-${++_exports}');
    await _run('export');
    return bytes;
  }

  @override
  Backup parse(Uint8List bytes) {
    if (problem case final problem?) throw BackupException(problem);
    return file;
  }

  @override
  Future<void> restore(Uint8List bytes) =>
      _run('restore ${utf8.decode(bytes)}');

  @override
  Future<void> wipe({required String language}) => _run('wipe $language');
}
