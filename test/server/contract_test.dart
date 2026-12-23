/// The server contract against the real SQL functions.
///
/// Over HTTP with `SUPABASE_URL`, `SUPABASE_KEY` and `SUPABASE_SERVICE_KEY` in
/// the environment, such as those of `supabase start`. Without them, straight
/// in the Postgres that `tool/test_server.sh --contract` starts. With neither
/// it is skipped.
library;

import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/data/sync/rpc_server.dart';
import 'package:melfi/data/sync/supabase_server.dart';
import 'package:melfi/data/sync/sync_server.dart';
import 'package:supabase/supabase.dart';

import '../support/psql_rpc.dart';
import '../support/sync_server_contract.dart';

void main() {
  final environment = Platform.environment;
  if (environment case {
    'SUPABASE_URL': final url,
    'SUPABASE_KEY': final key,
    'SUPABASE_SERVICE_KEY': final serviceKey,
  }) {
    // The test binding answers every request itself.
    setUpAll(() => HttpOverrides.global = null);
    _overHttp(url, key, serviceKey);
  } else if (environment case {
    'MELFI_PSQL': final psql,
    'MELFI_TEST_DB': final database,
  }) {
    _overPsql(psql, database);
  } else {
    test(
      'the server contract',
      () {},
      skip:
          'needs SUPABASE_URL, SUPABASE_KEY and SUPABASE_SERVICE_KEY, or '
          'tool/test_server.sh --contract',
    );
  }
}

void _overHttp(String url, String key, String serviceKey) {
  // No session to keep alive: a test is over long before its token is.
  const auth = AuthClientOptions(autoRefreshToken: false);
  late SupabaseClient admin;
  final clients = <SupabaseClient>[];
  final users = <String>[];

  setUpAll(() => admin = SupabaseClient(url, serviceKey, authOptions: auth));
  tearDown(() async {
    for (final client in clients) {
      await client.dispose();
    }
    clients.clear();
  });
  tearDownAll(() async {
    for (final user in users) {
      // The tests delete some themselves.
      await admin.auth.admin.deleteUser(user).catchError((_) {});
    }
    await admin.dispose();
  });

  SyncServer serverOf(SupabaseClient client) => SupabaseSyncServer(
    client,
    userId: () => client.auth.currentUser?.id,
    freshen: () async {},
  );

  Future<({String email, SupabaseClient client})> newClient({
    String? password,
  }) async {
    final random = Random.secure();
    final name = List.generate(16, (_) => random.nextInt(16).toRadixString(16));
    final email = 'contract-${name.join()}@example.com';
    final created = await admin.auth.admin.createUser(
      AdminUserAttributes(email: email, password: password, emailConfirm: true),
    );
    users.add(created.user!.id);
    final client = SupabaseClient(url, key, authOptions: auth);
    clients.add(client);
    return (email: email, client: client);
  }

  Future<SyncServer> newUser() async {
    final (:email, :client) = await newClient();
    // The code that the mail would hold.
    final link = await admin.auth.admin.generateLink(
      type: GenerateLinkType.magiclink,
      email: email,
    );
    await client.auth.verifyOTP(
      email: email,
      token: link.properties.emailOtp,
      type: OtpType.email,
    );
    return serverOf(client);
  }

  // Anyone can sign up with a password for an address that is not theirs.
  test('a session that began with a password opens nothing', () async {
    const password = 'P1!0123456789abcdef';
    final (:email, :client) = await newClient(password: password);
    await client.auth.signInWithPassword(email: email, password: password);
    await expectLater(
      serverOf(client).pull(schema: 4, after: 0),
      throwsA(isA<SyncSignedOut>()),
    );
  });

  _contract(newUser);
}

void _overPsql(String psql, String database) {
  final sessions = <PsqlSession>[];
  final users = <String>[];

  tearDown(() async {
    for (final session in sessions) {
      await session.close();
    }
    sessions.clear();
  });
  tearDownAll(() async {
    if (users.isEmpty) return;
    await psqlAdmin(
      psql,
      database,
      "delete from auth.users where id in ('${users.join("','")}')",
    );
  });

  Future<SyncServer> newUser() async {
    final user = await psqlAdmin(
      psql,
      database,
      'insert into auth.users (id) values (gen_random_uuid()) returning id',
    );
    users.add(user);
    final session = await PsqlSession.open(psql, database, user);
    sessions.add(session);
    return RpcSyncServer(
      (_, function, params) => session.call(function, params),
      userId: () => user,
    );
  }

  _contract(newUser);
}

void _contract(Future<SyncServer> Function() newUser) {
  syncServerContract(() async => (a: await newUser(), b: await newUser()));

  // Megabytes for every run, so the fake has a test of its own.
  test('a full account still takes a deletion', () async {
    final server = await newUser();
    final now = DateTime.utc(2026, 3, 1);
    var changes = 0;
    OutgoingRecord record(String id, Map<String, Object?> data) =>
        OutgoingRecord(
          kind: 'movements',
          id: id,
          data: data,
          changedAt: 0,
          version: ++changes,
        );
    // Postgres takes 20 bytes for each of the small ones, and 9 for {"n": ""}.
    const small = 200, room = 1024;
    const large = 16777216 - small * 20 - room;
    final records = [
      for (var i = 0; i < small; i++) record('$i', {'deleted_at': null}),
      for (var left = large, i = 0; left > 0; left -= 30000, i++)
        record('large$i', {'n': 'x' * (min(left, 30000) - 9)}),
    ];
    final replacement = await server.startReplacement(
      epoch: 0,
      lastNo: 0,
      schema: 4,
    );
    for (var start = 0; start < records.length; start += 100) {
      await server.addToReplacement(
        replacement: replacement,
        device: 'phone',
        now: now,
        firstNo: start + 1,
        records: records.sublist(start, min(start + 100, records.length)),
      );
    }
    await expectLater(
      server.addToReplacement(
        replacement: replacement,
        device: 'phone',
        now: now,
        firstNo: records.length + 1,
        records: [
          record('new', {'n': 'x' * 3000}),
        ],
      ),
      throwsA(isA<SyncAccountFull>()),
    );
    await server.commitReplacement(
      replacement: replacement,
      count: records.length,
    );

    Future<List<PushOutcome>> push(List<OutgoingRecord> records) async => [
      for (final result in await server.push(
        epoch: replacement,
        device: 'phone',
        schema: 4,
        now: now,
        records: records,
      ))
        result.outcome,
    ];
    expect(
      await push([
        record('new', {'n': 'x' * 3000}),
        record('0', {'deleted_at': null, 'n': 'x' * 3000}),
      ]),
      [PushOutcome.full, PushOutcome.full],
    );
    // Together they need more than the room that is left.
    expect(
      await push([
        for (var i = 0; i < small; i++)
          record('$i', {'deleted_at': 1700000000000}),
      ]),
      everyElement(PushOutcome.accepted),
    );
  });

  // Only a real server refuses these, so the fake is not asked.
  test('a note Postgres cannot hold does not hold a push back', () async {
    final server = await newUser();
    final replacement = await server.startReplacement(
      epoch: 0,
      lastNo: 0,
      schema: 4,
    );
    await server.commitReplacement(replacement: replacement, count: 0);
    final [result] = await server.push(
      epoch: replacement,
      device: 'phone',
      schema: 4,
      now: DateTime.utc(2026, 3, 1),
      records: [
        OutgoingRecord(
          kind: 'movements',
          id: '1',
          data: {
            'note': 'a${String.fromCharCodes([0, 0xD800])}b',
          },
          changedAt: 0,
          version: 1,
        ),
      ],
    );
    expect(result.outcome, PushOutcome.accepted);
    final page = await server.pull(schema: 4, after: 0);
    expect(page.records.single.data, {'note': 'ab'});
  });
}
