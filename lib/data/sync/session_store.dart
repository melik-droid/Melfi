/// Where the session is kept between two starts. Never in the database: that
/// goes into backups.
library;

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract interface class SessionStore {
  /// What was written last, or null.
  Future<String?> read();
  Future<void> write(String session);
  Future<void> clear();
}

/// The system's store for secrets. On the web all tabs share it.
class SecureSessionStore implements SessionStore {
  const SecureSessionStore([this._storage = const FlutterSecureStorage()]);

  final FlutterSecureStorage _storage;

  static const _key = 'melfi_session';

  @override
  Future<String?> read() async {
    try {
      return await _storage.read(key: _key);
    } catch (_) {
      // A phone restored from a backup has the text but not the key to it.
      return null;
    }
  }

  @override
  Future<void> write(String session) =>
      _storage.write(key: _key, value: session);

  @override
  Future<void> clear() => _storage.delete(key: _key);
}
