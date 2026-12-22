import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/language.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/data/db/providers.dart';
import 'package:melfi/data/platform/file_gateway.dart';
import 'package:melfi/data/repos/backup_repo.dart';
import 'package:melfi/domain/year_month.dart';
import 'package:melfi/features/ledger/ledger_model.dart';
import 'package:melfi/features/settings/data_page.dart';
import 'package:melfi/features/wallet/wallet_view.dart';

import '../../support/account.dart';
import '../../support/backup.dart';
import '../../support/db.dart';
import '../../support/files.dart';
import '../../support/haptics.dart';
import '../../support/ledger.dart';
import '../../support/sheet.dart';

void main() {
  late FakeFiles files;
  late FakeBackup backup;

  Future<ProviderContainer> open(
    WidgetTester t, {
    Size size = const Size(390, 844),
    double textScale = 1,
    AppPrefs prefs = const AppPrefs(),
  }) async {
    files = FakeFiles();
    backup = FakeBackup();
    final db = testDb();
    addTearDown(() async {
      // Lets go of what the page watches in the database.
      await closeApp(t);
      await db.close();
    });
    await t.runAsync(() async {
      await db.readSettings();
      await db.setSetting('theme_mode', 'dark');
    });
    await pumpSheet(
      t,
      dataPage(),
      overrides: [
        databaseProvider.overrideWithValue(db),
        ...ledgerOverrides(
          prefs: prefs,
          moves: FakeMoves(
            moves: [
              mv(
                'm',
                amount: 125050,
                date: DateTime(2026, 11, 3),
                note: 'Migros',
                category: 'market',
                card: 'max',
              ),
            ],
          ),
        ),
        fileGatewayProvider.overrideWithValue(files),
        backupRepoProvider.overrideWithValue(backup),
      ],
      size: size,
      textScale: textScale,
    );
    return ProviderScope.containerOf(t.element(find.byType(Scaffold).first));
  }

  testWidgets('lists the four actions and the warning', (t) async {
    await open(t);
    for (final text in [
      'Verilerim',
      'CSV olarak dışa aktar',
      'Yedek indir',
      'Yedekten geri yükle',
      'Tüm verileri sil',
      'Önce yedek indir. Geri al yalnız birkaç saniye durur.',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
  });

  testWidgets('the CSV holds the records', (t) async {
    await open(t);
    await tapOn(t, find.text('CSV olarak dışa aktar'));
    expect(files.calls, ['save melfi-hareketler-2026-11-30.csv']);
    final csv = utf8.decode(
      files.saved['melfi-hareketler-2026-11-30.csv']!,
      allowMalformed: false,
    );
    expect(csv, contains('03.11.2026;Gider;1250,50;Market;Maximum;;Migros;'));
    expect(find.text('CSV kaydedildi'), findsOneWidget);
  });

  testWidgets('a backup is saved', (t) async {
    await open(t);
    await tapOn(t, find.text('Yedek indir'));
    expect(backup.calls, ['export']);
    // The name's day comes from the app's clock.
    expect(files.calls, ['save melfi-yedek-2026-11-30.json']);
    expect(find.text('Yedek kaydedildi'), findsOneWidget);
  });

  for (final (row, done) in [
    ('CSV olarak dışa aktar', 'CSV kaydedildi'),
    ('Yedek indir', 'Yedek kaydedildi'),
  ]) {
    testWidgets('$row: backing out is quiet, a failure is said', (t) async {
      await open(t);
      files.cancelSave = true;
      await tapOn(t, find.text(row));
      expect(find.text(done), findsNothing);
      expect(find.text('Kaydedilemedi.'), findsNothing);
      files.error = StateError('disk');
      await tapOn(t, find.text(row));
      expect(find.text('Kaydedilemedi.'), findsOneWidget);
    });
  }

  testWidgets('restoring asks first, then can be undone', (t) async {
    final haptics = recordHaptics(t);
    await open(t);
    files.picked = utf8.encode('chosen');
    await tapOn(t, find.text('Yedekten geri yükle'));
    expect(files.calls, ['pick json']);
    expect(
      find.text(
        '5 Ekim 2026 tarihli yedek · 42 hareket. Şimdiki veriler bununla '
        'değişir.',
      ),
      findsOneWidget,
    );
    expect(backup.calls, isEmpty);
    haptics.clear();
    await tapOn(t, find.text('Geri yükle'));
    expect(backup.calls, ['export', 'restore chosen']);
    expect(find.text('Yedek geri yüklendi'), findsOneWidget);
    expect(haptics, ['successNotification']);
    expect(find.text('Geri yükle'), findsNothing);
    await tapOn(t, find.text('Geri al'));
    expect(backup.calls.last, 'restore snapshot-1');
  });

  testWidgets('backing out of picking changes nothing', (t) async {
    await open(t);
    await tapOn(t, find.text('Yedekten geri yükle'));
    expect(find.text('Geri yükle'), findsNothing);
    expect(backup.calls, isEmpty);
  });

  for (final (problem, message) in [
    (BackupProblem.notBackup, 'Bu dosya Melfi yedeği değil.'),
    (BackupProblem.newer, 'Bu yedek daha yeni bir sürümden.'),
    (BackupProblem.broken, 'Yedek bozuk; hiçbir şey değişmedi.'),
  ]) {
    testWidgets('a ${problem.name} file says why', (t) async {
      final haptics = recordHaptics(t);
      await open(t);
      files.picked = utf8.encode('x');
      backup.problem = problem;
      haptics.clear();
      await tapOn(t, find.text('Yedekten geri yükle'));
      expect(find.text(message), findsOneWidget);
      expect(find.text('Geri yükle'), findsNothing);
      expect(haptics, ['errorNotification']);
    });
  }

  testWidgets('a restore that fails says why and offers no undo', (t) async {
    await open(t);
    files.picked = utf8.encode('x');
    await tapOn(t, find.text('Yedekten geri yükle'));
    backup.error = const BackupException(BackupProblem.broken);
    // The snapshot is taken before the failure.
    backup.delay = () async {
      if (backup.calls.last == 'export') backup.error = null;
      if (backup.calls.last.startsWith('restore')) {
        backup.error = const BackupException(BackupProblem.broken);
      }
    };
    await tapOn(t, find.text('Geri yükle'));
    expect(find.text('Yedek bozuk; hiçbir şey değişmedi.'), findsOneWidget);
    expect(find.text('Geri al'), findsNothing);
  });

  testWidgets('deleting everything takes two taps and can be undone', (
    t,
  ) async {
    final haptics = recordHaptics(t);
    await open(t);
    await tapOn(t, find.text('Tüm verileri sil'));
    expect(backup.calls, isEmpty);
    expect(find.text('Silmek için tekrar dokun'), findsOneWidget);
    haptics.clear();
    await tapOn(t, find.text('Silmek için tekrar dokun'));
    expect(backup.calls, ['export', 'wipe tr']);
    expect(find.text('Tüm veriler silindi'), findsOneWidget);
    expect(haptics, ['warningNotification']);
    expect(find.text('Tüm verileri sil'), findsOneWidget);
    await tapOn(t, find.text('Geri al'));
    expect(backup.calls.last, 'restore snapshot-1');
  });

  testWidgets('starting over passes the language on screen', (t) async {
    await open(t, prefs: const AppPrefs(language: AppLanguage.en));
    // The harness has no localization delegates, so the words stay Turkish.
    await tapOn(t, find.text('Tüm verileri sil'));
    await tapOn(t, find.text('Silmek için tekrar dokun'));
    expect(backup.calls, ['export', 'wipe en']);
  });

  testWidgets('another action disarms the delete', (t) async {
    await open(t);
    await tapOn(t, find.text('Tüm verileri sil'));
    await tapOn(t, find.text('Yedek indir'));
    expect(find.text('Silmek için tekrar dokun'), findsNothing);
    await tapOn(t, find.text('Tüm verileri sil'));
    expect(backup.calls, ['export']);
  });

  testWidgets('without a snapshot nothing is deleted', (t) async {
    await open(t);
    backup.error = StateError('disk');
    await tapOn(t, find.text('Tüm verileri sil'));
    await tapOn(t, find.text('Silmek için tekrar dokun'));
    expect(backup.calls, ['export']);
    expect(find.text('Silinemedi.'), findsOneWidget);
  });

  testWidgets('a double tap deletes once', (t) async {
    await open(t);
    await tapOn(t, find.text('Tüm verileri sil'));
    final gate = Completer<void>();
    backup.delay = () => gate.future;
    await t.tap(find.text('Silmek için tekrar dokun'));
    await t.pump();
    await t.tap(find.textContaining('sil'), warnIfMissed: false);
    await t.tap(find.text('Yedek indir'), warnIfMissed: false);
    await t.pump();
    gate.complete();
    await t.pumpAndSettle();
    expect(backup.calls, ['export', 'wipe tr']);
  });

  testWidgets('a wipe forgets the open card and month and rereads settings', (
    t,
  ) async {
    final container = await open(t);
    container.read(walletViewProvider.notifier).showCard('max');
    container.listen(monthTotalsProvider, (_, _) {});
    await t.pumpAndSettle();
    container.read(selectedMonthProvider.notifier).state = YearMonth(2026, 10);
    expect(container.read(prefsProvider).themeMode, ThemeMode.system);
    await tapOn(t, find.text('Tüm verileri sil'));
    await tapOn(t, find.text('Silmek için tekrar dokun'));
    await t.runAsync(pumpEventQueue);
    await t.pumpAndSettle();
    expect(container.read(walletViewProvider).selectedCardId, isNull);
    expect(container.read(selectedMonthProvider), isNull);
    expect(container.read(prefsProvider).themeMode, ThemeMode.dark);
    expect(t.takeException(), isNull);
  });

  testWidgets('no overflow on a small screen with large text', (t) async {
    await open(t, size: const Size(320, 640), textScale: 1.6);
    files.picked = utf8.encode('x');
    await tapOn(t, find.text('Yedekten geri yükle'));
    await t.ensureVisible(find.text('Geri yükle'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
