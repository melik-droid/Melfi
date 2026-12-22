import 'package:drift/drift.dart' show DataClass;
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/sync/user_edits.dart';

/// Saves as without an account, for screens on fake repositories, and keeps
/// what the forms say they were opened with.
class PlainEdits implements UserEdits {
  final opened = <List<DataClass>>[];

  @override
  Future<T> over<T>(
    List<DataClass> opened,
    Future<T> Function() write, {
    bool revive = true,
  }) {
    this.opened.add(opened);
    return write();
  }

  @override
  Future<EditMark> mark() async => (epoch: 0, cursor: 0);

  @override
  Future<T> since<T>(Future<EditMark> mark, Future<T> Function() write) =>
      write();

  @override
  AppDatabase get db => throw UnimplementedError();
}
