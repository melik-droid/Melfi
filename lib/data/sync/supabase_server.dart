/// The server on Supabase.
library;

import 'package:supabase/supabase.dart';

import 'rpc_server.dart';
import 'sync_server.dart';

/// [SyncServer] as the user signed in to [SupabaseClient] sees it.
class SupabaseSyncServer extends RpcSyncServer {
  SupabaseSyncServer(SupabaseClient client) : super(_rpcOf(client));
}

Rpc _rpcOf(SupabaseClient client) => (function, params) async {
  try {
    return await client.rpc<Object?>(function, params: params);
  } on PostgrestException catch (e) {
    throw _failure(e.code);
  } on AuthException catch (e) {
    // The token had run out and could not be renewed.
    throw switch (e) {
      AuthRetryableFetchException() => const SyncOffline(),
      AuthUnknownException() => const SyncServerFailure(),
      _ when e.statusCode == '429' => const SyncOffline(),
      _ => const SyncSignedOut(),
    };
  } on FormatException {
    throw const SyncServerFailure();
  } on Exception {
    // No answer at all. The kinds differ by platform: a socket, a handshake,
    // the client's own.
    throw const SyncOffline();
  }
};

/// [code] is that of Postgres or PostgREST, or the HTTP status when the answer
/// has none.
SyncException _failure(String? code) => switch (code) {
  // Without a token the request is anonymous, which may run nothing: 42501.
  '401' ||
  '42501' ||
  'PGRST301' ||
  'PGRST302' ||
  'PGRST303' => const SyncSignedOut(),
  // Trying later helps. PGRST00x: PostgREST cannot reach the database.
  '408' || '429' || '502' || '503' || '504' => const SyncOffline(),
  'PGRST000' || 'PGRST001' || 'PGRST002' || 'PGRST003' => const SyncOffline(),
  // Postgres: a lost connection, or out of connections, memory or disk.
  final code?
      when code.length == 5 &&
          (code.startsWith('08') || code.startsWith('53')) &&
          code != '53400' =>
    const SyncOffline(),
  _ => const SyncServerFailure(),
};
