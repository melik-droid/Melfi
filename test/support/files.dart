import 'dart:typed_data';

import 'package:melfi/data/platform/file_gateway.dart';

/// Keeps what would have been saved or shared.
class FakeFiles implements FileGateway {
  final calls = <String>[];
  final saved = <String, Uint8List>{};
  final shared = <String, String>{};

  /// What [pick] returns; null is a user backing out.
  Uint8List? picked;

  /// Whether the user backs out of saving.
  bool cancelSave = false;

  /// Thrown by every call while set.
  Object? error;
  Future<void> Function()? delay;

  Future<void> _run(String call) async {
    calls.add(call);
    await delay?.call();
    if (error case final error?) throw error;
  }

  @override
  Future<bool> save(String name, Uint8List bytes) async {
    await _run('save $name');
    if (cancelSave) return false;
    saved[name] = bytes;
    return true;
  }

  @override
  Future<Uint8List?> pick(List<String> extensions) async {
    await _run('pick ${extensions.join(',')}');
    return picked;
  }

  @override
  Future<void> share(String name, String text) async {
    await _run('share $name');
    shared[name] = text;
  }
}
