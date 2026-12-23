/// Where accounts live. A build is told with
/// `--dart-define=SUPABASE_URL=… --dart-define=SUPABASE_KEY=…`; one that is
/// not, such as a fork's, has no sync.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase/supabase.dart' show SupabaseClient;

import '../data/sync/session_store.dart';
import '../data/sync/supabase_auth.dart';
import '../data/sync/supabase_client.dart';
import '../data/sync/sync_auth.dart';

const _url = String.fromEnvironment('SUPABASE_URL');
const _key = String.fromEnvironment('SUPABASE_KEY');

/// The project's address and publishable key, or null.
const ({String url, String key})? syncConfig = _url == '' || _key == ''
    ? null
    : (url: _url, key: _key);

/// Whether the app may offer an account: this build knows where they live.
final syncOfferedProvider = Provider<bool>((ref) => syncConfig != null);

/// The app's one connection to Supabase, or null without [syncConfig].
final supabaseProvider =
    Provider<({SupabaseClient client, SupabaseAuth auth})?>((ref) {
      final config = syncConfig;
      if (config == null) return null;
      final transport = PatientClient();
      final client = newSupabaseClient(config.url, config.key, transport);
      final auth = SupabaseAuth(client, const SecureSessionStore());
      ref.onDispose(() {
        unawaited(auth.dispose());
        client.dispose().whenComplete(transport.close).ignore();
      });
      return (client: client, auth: auth);
    });

/// Signing in, or null where the app has no sync.
final syncAuthProvider = Provider<SyncAuth?>(
  (ref) => ref.watch(supabaseProvider)?.auth,
);
