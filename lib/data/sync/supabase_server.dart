/// The server on Supabase.
library;

import 'package:supabase/supabase.dart';

import 'rpc_server.dart';
import 'sync_server.dart';

/// [SyncServer] as the user signed in to [SupabaseClient] sees it.
class SupabaseSyncServer extends RpcSyncServer {
  /// [userId] says who is signed in. The client cannot: it loses its session
  /// for a moment when another tab renews it.
  ///
  /// [freshen] is waited for before every request: it sees to a token that is
  /// good, or throws a [SyncException].
  SupabaseSyncServer(
    SupabaseClient client, {
    required super.userId,
    required Future<void> Function() freshen,
  }) : super(_rpcOf(client, userId, freshen));
}

Rpc _rpcOf(
  SupabaseClient client,
  String? Function() userId,
  Future<void> Function() freshen,
) => (user, function, params) async {
  await freshen();
  final session = client.auth.currentSession;
  if (userId() != user) throw const SyncSignedOut();
  // The library is about to get its session back. The next call has it.
  if (session?.user.id != user) throw const SyncOffline();
  try {
    // This token, whatever session the library has by the time it sends.
    return await client
        .rpc<Object?>(function, params: params)
        .setHeader('Authorization', 'Bearer ${session!.accessToken}');
  } on PostgrestException catch (e) {
    throw _failure(e.code);
  } on AuthException catch (e) {
    // The token ran out since, and the library could not renew it. Whether the
    // session is over is not for it to say.
    if (e is! AuthRetryableFetchException) await freshen();
    throw const SyncOffline();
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
