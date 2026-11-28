import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../database/app_database.dart';
import '../database/database_provider.dart';

class SyncConfig {
  const SyncConfig({
    required this.supabaseUrl,
    required this.supabaseAnonKey,
    this.lastSyncedAt,
  });

  final String supabaseUrl;
  final String supabaseAnonKey;
  final DateTime? lastSyncedAt;

  bool get isConfigured =>
      supabaseUrl.trim().isNotEmpty && supabaseAnonKey.trim().isNotEmpty;
}

class SyncRunResult {
  const SyncRunResult({
    required this.pushedCount,
    required this.failedCount,
    required this.message,
  });

  final int pushedCount;
  final int failedCount;
  final String message;
}

/// Local-first -> Supabase outbox push/pull senkronizasyon servisi.
class SupabaseSyncService {
  SupabaseSyncService(this._db);

  final AppDatabase _db;

  static const _urlKey = 'melfi_supabase_url';
  static const _anonKey = 'melfi_supabase_anon_key';
  static const _lastSyncKey = 'melfi_last_sync_iso';

  static bool _initialized = false;

  Future<SyncConfig> loadConfig() async {
    final prefs = await SharedPreferences.getInstance();
    final lastSyncIso = prefs.getString(_lastSyncKey);
    return SyncConfig(
      supabaseUrl: prefs.getString(_urlKey) ?? '',
      supabaseAnonKey: prefs.getString(_anonKey) ?? '',
      lastSyncedAt: lastSyncIso != null ? DateTime.tryParse(lastSyncIso) : null,
    );
  }

  Future<void> saveConfig({
    required String url,
    required String anonKey,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_urlKey, url.trim());
    await prefs.setString(_anonKey, anonKey.trim());
  }

  Future<bool> ensureInitialized() async {
    if (_initialized) return true;
    final config = await loadConfig();
    if (!config.isConfigured) return false;
    try {
      await Supabase.initialize(
        url: config.supabaseUrl,
        publishableKey: config.supabaseAnonKey,
      );
      _initialized = true;
      return true;
    } catch (_) {
      return false;
    }
  }

  bool get isSignedIn {
    if (!_initialized) return false;
    return Supabase.instance.client.auth.currentUser != null;
  }

  String? get currentUserEmail {
    if (!_initialized) return null;
    return Supabase.instance.client.auth.currentUser?.email;
  }

  Future<void> signInWithPassword({
    required String email,
    required String password,
  }) async {
    final ready = await ensureInitialized();
    if (!ready) {
      throw StateError('Önce Supabase URL ve Anon Key bilgilerini kaydedin.');
    }
    await Supabase.instance.client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<void> signUpWithPassword({
    required String email,
    required String password,
  }) async {
    final ready = await ensureInitialized();
    if (!ready) {
      throw StateError('Önce Supabase URL ve Anon Key bilgilerini kaydedin.');
    }
    await Supabase.instance.client.auth.signUp(
      email: email.trim(),
      password: password,
    );
  }

  Future<void> signOut() async {
    if (!_initialized) return;
    await Supabase.instance.client.auth.signOut();
  }

  /// Bekleyen outbox kayıtlarını Supabase'e gönderir (Local-first push).
  Future<SyncRunResult> pushPendingOutbox() async {
    final ready = await ensureInitialized();
    if (!ready) {
      return const SyncRunResult(
        pushedCount: 0,
        failedCount: 0,
        message: 'Supabase yapılandırılmamış (yalnızca yerel modda çalışıyor).',
      );
    }

    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) {
      return const SyncRunResult(
        pushedCount: 0,
        failedCount: 0,
        message: 'Senkronizasyon için önce Supabase hesabınla giriş yap.',
      );
    }

    final items = await (_db.select(
      _db.syncOutbox,
    )..orderBy([(t) => OrderingTerm.asc(t.createdAt)])).get();

    if (items.isEmpty) {
      return const SyncRunResult(
        pushedCount: 0,
        failedCount: 0,
        message: 'Tüm veriler güncel, bekleyen değişiklik yok.',
      );
    }

    var pushed = 0;
    var failed = 0;

    for (final item in items) {
      try {
        final payload = Map<String, dynamic>.from(
          jsonDecode(item.payloadJson) as Map,
        );
        payload['user_id'] = user.id;

        if (item.operation == 'delete') {
          await client
              .from(item.tableNameCol)
              .update(payload)
              .eq('id', item.recordId)
              .eq('user_id', user.id);
        } else {
          await client.from(item.tableNameCol).upsert(payload);
        }

        await (_db.delete(
          _db.syncOutbox,
        )..where((t) => t.id.equals(item.id))).go();
        pushed++;
      } catch (e) {
        failed++;
        await (_db.update(
          _db.syncOutbox,
        )..where((t) => t.id.equals(item.id))).write(
          SyncOutboxCompanion(
            retryCount: Value(item.retryCount + 1),
            lastError: Value(e.toString()),
          ),
        );
      }
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _lastSyncKey,
      DateTime.now().toUtc().toIso8601String(),
    );

    return SyncRunResult(
      pushedCount: pushed,
      failedCount: failed,
      message: failed == 0
          ? '$pushed kayıt Supabase ile eşitlendi.'
          : '$pushed kayıt gönderildi, $failed kayıt beklemede.',
    );
  }
}

final syncServiceProvider = Provider<SupabaseSyncService>((ref) {
  return SupabaseSyncService(ref.watch(databaseProvider));
});
