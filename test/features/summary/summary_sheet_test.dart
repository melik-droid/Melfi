import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/platform/file_gateway.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/domain/year_month.dart';
import 'package:melfi/features/summary/summary_sheet.dart';

import '../../support/files.dart';
import '../../support/haptics.dart';
import '../../support/ledger.dart';
import '../../support/sheet.dart';
import '../../support/summary.dart';

void main() {
  late FakeFiles files;

  Future<void> open(
    WidgetTester t, {
    AppPrefs prefs = const AppPrefs(),
    List<Movement>? moves,
    Size size = const Size(390, 844),
    double textScale = 1,
  }) {
    files = FakeFiles();
    final data = summaryData(moves: moves);
    return pumpSheet(
      t,
      summaryPage(YearMonth(2026, 11)),
      overrides: [
        ...ledgerOverrides(
          prefs: prefs,
          wallet: data.wallet,
          debts: data.debts,
          moves: FakeMoves(
            moves: data.moves,
            purchases: data.purchases.values.toList(),
            names: data.names,
          ),
          categories: FakeCategories(categories: data.categories),
          recurring: FakeRecurring(rules: [for (final v in data.rules) v.rule]),
        ),
        fileGatewayProvider.overrideWithValue(files),
      ],
      size: size,
      textScale: textScale,
    );
  }

  String preview(WidgetTester t) =>
      t.widget<SelectableText>(find.byKey(const Key('summaryPreview'))).data!;

  /// The clipboard writes asked for; [fail] refuses them.
  List<String> clipboard(WidgetTester t, {bool fail = false}) {
    final copied = <String>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          if (fail) throw PlatformException(code: 'no');
          copied.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    addTearDown(
      () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    return copied;
  }

  bool stepEnabled(WidgetTester t, String label) =>
      t
          .widget<MIconButton>(
            find.byWidgetPredicate((w) => w is MIconButton && w.label == label),
          )
          .onPressed !=
      null;

  Finder step(String label) =>
      find.byWidgetPredicate((w) => w is MIconButton && w.label == label);

  testWidgets('shows the month, its figures and the document', (t) async {
    await open(t);
    expect(find.text('Ay sonu özeti'), findsOneWidget);
    expect(find.text('Kasım 2026'), findsOneWidget);
    expect(find.text('Gelir'), findsOneWidget);
    expect(find.text('₺42.000'), findsOneWidget);
    expect(find.text('Gider'), findsOneWidget);
    expect(find.text('₺6.400,50'), findsOneWidget);
    expect(find.text('Tasarruf'), findsWidgets);
    expect(find.text('%85'), findsOneWidget);
    // The categories that took the most.
    expect(find.text('Diğer'), findsOneWidget);
    expect(find.text('₺4.450'), findsOneWidget);
    expect(find.text('Market'), findsOneWidget);
    expect(find.text('Yemek'), findsOneWidget);
    expect(find.text('Önizleme · melfi-2026-11.md'), findsOneWidget);
    final doc = preview(t);
    expect(doc, startsWith('# Melfi · Kasım 2026 özeti'));
    expect(find.text('≈ ${(doc.length / 3).round()} token'), findsOneWidget);
    for (final text in [
      'Belgeyi kopyala',
      '.md kaydet',
      'Paylaş',
      'Ne konuşmak istiyorsun?',
      'Bütçe önerisi',
      'Borç planı',
      'Sadece özet',
      'Belgeye girsin',
      'Hareket listesi',
      'Kart ve borç durumu',
      'Hesaplar ve bakiyeler',
      'Tekrarlayanlar',
      'Gizlilik',
      'Satıcı adlarını gizle',
      'Yerine kategori yazılır.',
      'Kart ve hesap adlarını gizle',
      'Kart 1, Hesap 1 diye geçer.',
      'Tutarları yuvarla',
      'En yakın 100 liraya.',
      'Bu belge mali bilgilerini içerir. Gönderdiğin servis bunu '
          'saklayabilir.',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(files.calls, isEmpty);
  });

  testWidgets('only the four largest categories are drawn', (t) async {
    await open(
      t,
      moves: [
        for (final (i, id) in ['market', 'yemek', 'diger', 'a', 'b'].indexed)
          mv(
            id,
            amount: (9 - i) * 100,
            date: DateTime(2026, 11, 2),
            category: id,
            account: 'is',
          ),
      ],
    );
    expect(find.byType(SummaryCategoryBar), findsNWidgets(4));
  });

  testWidgets('the arrows move between months with records', (t) async {
    await open(t);
    expect(stepEnabled(t, 'Sonraki ay'), isFalse);
    await tapOn(t, step('Önceki ay'));
    expect(find.text('Ekim 2026'), findsOneWidget);
    expect(preview(t), startsWith('# Melfi · Ekim 2026 özeti'));
    expect(find.text('Önizleme · melfi-2026-10.md'), findsOneWidget);
    expect(stepEnabled(t, 'Önceki ay'), isFalse);
    await tapOn(t, step('Sonraki ay'));
    expect(preview(t), startsWith('# Melfi · Kasım 2026 özeti'));
  });

  testWidgets('the topic and the note change the document', (t) async {
    final haptics = recordHaptics(t);
    await open(t);
    haptics.clear();
    await tapOn(t, find.text('Borç planı'));
    expect(preview(t), contains('Kart ve kredi borçlarımı'));
    expect(haptics, ['selectionClick']);
    await typeInto(t, 'Ek sorun ya da notun', 'Tatil planım var.');
    expect(preview(t), contains('Ek notum: Tatil planım var.'));
  });

  testWidgets('each switch changes the document', (t) async {
    await open(t);
    for (final (label, gone) in [
      ('Hareket listesi', '## Bu ayın hareketleri'),
      ('Kart ve borç durumu', '## Kartlar'),
      ('Hesaplar ve bakiyeler', '## Hesaplar ve bakiyeler'),
      ('Tekrarlayanlar', '## Tekrarlayan gelir'),
      ('Satıcı adlarını gizle', 'Migros'),
      ('Kart ve hesap adlarını gizle', 'Maximum'),
    ]) {
      expect(preview(t), contains(gone), reason: label);
      await tapOn(t, find.text(label));
      expect(preview(t), isNot(contains(gone)), reason: label);
      // Back as it was, for the next one.
      await tapOn(t, find.text(label));
    }
    await tapOn(t, find.text('Tutarları yuvarla'));
    expect(preview(t), contains('~₺'));
  });

  testWidgets('copying puts the document on the clipboard', (t) async {
    final copied = clipboard(t);
    await open(t);
    await tapOn(t, find.text('Belgeyi kopyala'));
    expect(copied, [preview(t)]);
    expect(find.text('Belge kopyalandı'), findsOneWidget);
    expect(find.text('Geri al'), findsNothing);
  });

  testWidgets('a refused clipboard says what to do', (t) async {
    clipboard(t, fail: true);
    await open(t);
    await tapOn(t, find.text('Belgeyi kopyala'));
    expect(find.text('Kopyalanamadı. Metni seçip kopyala.'), findsOneWidget);
  });

  testWidgets('saving writes the file once, whatever the taps', (t) async {
    await open(t);
    final gate = Completer<void>();
    files.delay = () => gate.future;
    await t.ensureVisible(find.text('.md kaydet'));
    await t.pumpAndSettle();
    await t.tap(find.text('.md kaydet'));
    await t.pump();
    await t.tap(find.text('.md kaydet'), warnIfMissed: false);
    await t.tap(find.text('Paylaş'), warnIfMissed: false);
    await t.pump();
    gate.complete();
    await t.pumpAndSettle();
    expect(files.calls, ['save melfi-2026-11.md']);
    expect(utf8.decode(files.saved['melfi-2026-11.md']!), preview(t));
    expect(find.text('Belge kaydedildi'), findsOneWidget);
  });

  testWidgets('backing out of saving says nothing', (t) async {
    await open(t);
    files.cancelSave = true;
    await tapOn(t, find.text('.md kaydet'));
    expect(find.text('Belge kaydedildi'), findsNothing);
    expect(find.text('Kaydedilemedi.'), findsNothing);
  });

  testWidgets('failures are said', (t) async {
    final haptics = recordHaptics(t);
    await open(t);
    files.error = StateError('disk');
    haptics.clear();
    await tapOn(t, find.text('.md kaydet'));
    expect(find.text('Kaydedilemedi.'), findsOneWidget);
    expect(haptics, ['errorNotification']);
    await tapOn(t, find.text('Paylaş'));
    expect(find.text('Paylaşılamadı.'), findsOneWidget);
  });

  testWidgets('sharing hands over the document', (t) async {
    await open(t);
    await tapOn(t, find.text('Paylaş'));
    expect(files.shared['melfi-2026-11.md'], preview(t));
  });

  testWidgets('hidden amounts cover the figures, not the document', (t) async {
    await open(t, prefs: const AppPrefs(hideAmounts: true));
    expect(find.text('₺42.000'), findsNothing);
    expect(find.text('₺***'), findsWidgets);
    expect(find.text('%85'), findsNothing);
    expect(preview(t), contains('₺42.000'));
  });

  testWidgets('figures sit at the right edge with short text', (t) async {
    await open(t, size: const Size(600, 900));
    final right = t.getTopRight(find.byType(SummaryCategoryBar).first).dx;
    expect(t.getTopRight(find.text('₺4.450')).dx, closeTo(right, 0.5));
    expect(
      t.getTopRight(find.textContaining(' token')).dx,
      closeTo(right + 15, 1),
    );
  });

  testWidgets('no overflow on a small screen with large text', (t) async {
    await open(t, size: const Size(320, 640), textScale: 1.6);
    expect(t.takeException(), isNull);
    await t.ensureVisible(find.byKey(const Key('summaryPreview')));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
