import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/app/sync_config.dart';
import 'package:melfi/app/sync_service.dart';

import 'devices.dart';
import 'fake_sync_auth.dart';
import 'fake_sync_server.dart';

/// An app that has sync, with [auth] and [server] behind it. The server sees
/// whoever is signed in to [auth]. The database is the test's to override.
List<Override> syncOverrides(FakeSyncAuth auth, FakeSyncServer server) => [
  syncOfferedProvider.overrideWithValue(true),
  syncAuthProvider.overrideWithValue(auth),
  syncServerProvider.overrideWithValue(server.session(() => auth.user?.id)),
];

/// Another device, signed in as [email], whose account holds [records] of the
/// user's own: bank accounts "Banka 1", "Banka 2" and so on.
Future<Device> accountOf(
  FakeSyncServer server,
  String email, {
  int records = 1,
}) async {
  final id = FakeSyncAuth.idOf(email);
  final device = Device(server)..user = id;
  for (var i = 1; i <= records; i++) {
    await device.accounts.add(name: 'Banka $i', balanceKurus: i * 100);
  }
  await device.switcher.link(id, keepDevice: true);
  return device;
}

/// Takes the app off the screen at the end of a test, so that what its sync
/// watches in the database can let go.
Future<void> closeApp(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(milliseconds: 1));
}
