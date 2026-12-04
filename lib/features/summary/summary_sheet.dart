import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../data/platform/file_gateway.dart';
import '../../design/design.dart';
import '../../domain/ledger.dart';
import '../../domain/year_month.dart';
import '../ledger/ledger_model.dart';
import '../payments/amount_parts.dart';
import '../wallet/wallet_ui.dart';
import 'summary_doc.dart';
import 'summary_model.dart';

/// The month as a document to copy, save or share.
SheetPage summaryPage(YearMonth month) =>
    SheetPage(title: 'Ay sonu özeti', builder: (_) => _Summary(month));

const _goals = [
  (SummaryGoal.saving, 'Tasarruf'),
  (SummaryGoal.budget, 'Bütçe önerisi'),
  (SummaryGoal.debt, 'Borç planı'),
  (SummaryGoal.overview, 'Sadece özet'),
];

class _Summary extends ConsumerStatefulWidget {
  const _Summary(this.month);

  final YearMonth month;

  @override
  ConsumerState<_Summary> createState() => _SummaryState();
}

class _SummaryState extends ConsumerState<_Summary> {
  late YearMonth _month = widget.month;
  SummaryOptions _options = const SummaryOptions();
  final _note = TextEditingController();

  /// One action at a time: a second tap must not save twice.
  bool _busy = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _set(SummaryOptions options) => setState(() => _options = options);

  /// Runs [action] and says [failed] if it throws; [done] is said when it
  /// returns true.
  Future<void> _run(
    Future<bool> Function() action, {
    required String failed,
    String? done,
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    final toast = ref.read(toastProvider.notifier);
    try {
      if (await action() && done != null) toast.show(done);
    } catch (_) {
      toast.show(failed, haptic: Haptic.error);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(prefsProvider);
    final (:first, :last) = ref.watch(monthRangeProvider);
    final data = ref.watch(summaryDataProvider(_month)).value;
    if (data == null) return const SizedBox.shrink();
    final c = context.colors;
    final doc = buildSummary(data, _options);
    final name = summaryFileName(_month);
    final files = ref.read(fileGatewayProvider);

    Widget title(String text) =>
        Text(text, style: walletText(context, 13, weight: FontWeight.w600));

    Widget switches(List<(String, String?, bool, SummaryOptions)> rows) =>
        MCard(
          padding: EdgeInsets.zero,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (i, (label, sub, value, next)) in rows.indexed) ...[
                if (i > 0) Divider(height: 1, thickness: 1, color: c.line),
                MSwitchRow(
                  label: label,
                  sub: sub,
                  value: value,
                  onChanged: (_) => _set(next),
                ),
              ],
            ],
          ),
        );

    final o = _options;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            MIconButton(
              icon: Lu.chevronLeft,
              label: 'Önceki ay',
              haptic: Haptic.select,
              onPressed: _month > first
                  ? () => setState(() => _month = _month + -1)
                  : null,
            ),
            Expanded(
              child: Text(
                _month.title,
                textAlign: TextAlign.center,
                style: walletText(context, 17, weight: FontWeight.w600),
              ),
            ),
            MIconButton(
              icon: Lu.chevronRight,
              label: 'Sonraki ay',
              haptic: Haptic.select,
              onPressed: _month < last
                  ? () => setState(() => _month = _month + 1)
                  : null,
            ),
          ],
        ),
        const SizedBox(height: 12),
        _Figures(data: data, prefs: prefs),
        const SizedBox(height: 16),
        MButton(
          label: 'Belgeyi kopyala',
          onPressed: _busy
              ? null
              : () => _run(
                  () async {
                    await Clipboard.setData(ClipboardData(text: doc));
                    return true;
                  },
                  done: 'Belge kopyalandı',
                  failed: 'Kopyalanamadı. Metni seçip kopyala.',
                ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: MButton(
                label: '.md kaydet',
                kind: MButtonKind.outline,
                onPressed: _busy
                    ? null
                    : () => _run(
                        () => files.save(name, utf8.encode(doc)),
                        done: 'Belge kaydedildi',
                        failed: 'Kaydedilemedi.',
                      ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: MButton(
                label: 'Paylaş',
                kind: MButtonKind.outline,
                onPressed: _busy
                    ? null
                    : () => _run(() async {
                        await files.share(name, doc);
                        return true;
                      }, failed: 'Paylaşılamadı.'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        title('Ne konuşmak istiyorsun?'),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          children: [
            for (final (goal, label) in _goals)
              PickChip(
                label: label,
                selected: o.goal == goal,
                onTap: () => _set(o.copyWith(goal: goal)),
              ),
          ],
        ),
        const SizedBox(height: 8),
        MTextField(
          label: 'Ek sorun ya da notun',
          hint: 'Ek sorun ya da notun',
          showLabel: false,
          controller: _note,
          onChanged: (text) => _set(_options.copyWith(note: text)),
        ),
        const SizedBox(height: 16),
        title('Belgeye girsin'),
        const SizedBox(height: 8),
        switches([
          ('Hareket listesi', null, o.moves, o.copyWith(moves: !o.moves)),
          ('Kart ve borç durumu', null, o.cards, o.copyWith(cards: !o.cards)),
          (
            'Hesaplar ve bakiyeler',
            null,
            o.accounts,
            o.copyWith(accounts: !o.accounts),
          ),
          (
            'Tekrarlayanlar',
            null,
            o.recurring,
            o.copyWith(recurring: !o.recurring),
          ),
        ]),
        const SizedBox(height: 16),
        title('Gizlilik'),
        const SizedBox(height: 8),
        switches([
          (
            'Satıcı adlarını gizle',
            'Yerine kategori yazılır.',
            o.hideShops,
            o.copyWith(hideShops: !o.hideShops),
          ),
          (
            'Kart ve hesap adlarını gizle',
            'Kart 1, Hesap 1 diye geçer.',
            o.hideNames,
            o.copyWith(hideNames: !o.hideNames),
          ),
          (
            'Tutarları yuvarla',
            'En yakın 100 liraya.',
            o.round,
            o.copyWith(round: !o.round),
          ),
        ]),
        const SizedBox(height: 8),
        const FormNote(
          'Bu belge mali bilgilerini içerir. Gönderdiğin servis bunu '
          'saklayabilir.',
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text(
                'Önizleme · $name',
                style: walletText(context, 12, color: c.muted),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '≈ ${summaryTokens(doc)} token',
              style: walletText(context, 12, color: c.muted),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          constraints: const BoxConstraints(maxHeight: 300),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(Radii.button),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(14),
            child: SizedBox(
              width: double.infinity,
              child: SelectableText(
                doc,
                key: const Key('summaryPreview'),
                style: walletText(
                  context,
                  11,
                ).copyWith(fontFamily: 'GeistMono', height: 1.6),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The month at a glance, as the app shows amounts.
class _Figures extends StatelessWidget {
  const _Figures({required this.data, required this.prefs});

  final SummaryData data;
  final AppPrefs prefs;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final month = [
      for (final m in data.moves)
        if (isShown(m, data.today) && data.month.contains(m.date)) m,
    ];
    final totals = totalsOf(month);
    final spent = <String, int>{};
    for (final m in month) {
      if (m.kind != 'expense') continue;
      final id = m.categoryId ?? '';
      spent[id] = (spent[id] ?? 0) + m.amountKurus;
    }
    final top = spent.keys.toList()
      ..sort((a, b) => spent[b]!.compareTo(spent[a]!));
    final names = {for (final cat in data.categories) cat.id: cat.name};
    // A rate is a figure about money too.
    final rate = prefs.hideAmounts
        ? '***'
        : totals.income <= 0
        ? '—'
        : '${totals.left < 0 ? '−' : ''}%'
              '${(totals.left.abs() * 100 / totals.income).round()}';

    return MCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Figure(
                  label: 'Gelir',
                  value: prefs.money(totals.income),
                  size: 17,
                  color: c.income,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Figure(
                  label: 'Gider',
                  value: prefs.money(totals.expense),
                  size: 17,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Figure(label: 'Tasarruf', value: rate, size: 17),
              ),
            ],
          ),
          if (top.isNotEmpty) const SizedBox(height: 6),
          for (final id in top.take(4))
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: SummaryCategoryBar(
                name: names[id] ?? '—',
                value: prefs.money(spent[id]!),
                share: spent[id]! / spent[top.first]!,
              ),
            ),
        ],
      ),
    );
  }
}

/// A category's name, its bar against the largest one, and what it took.
class SummaryCategoryBar extends StatelessWidget {
  const SummaryCategoryBar({
    super.key,
    required this.name,
    required this.value,
    required this.share,
  });

  final String name;
  final String value;
  final double share;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Row(
      children: [
        SizedBox(
          width: box.maxWidth * 0.24,
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: walletText(context, 12),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ShareBar(
            share: share,
            color: context.colors.accent,
            height: 6,
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: box.maxWidth * 0.26,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerEnd,
            child: Text(
              value,
              maxLines: 1,
              style: walletText(context, 12, weight: FontWeight.w600),
            ),
          ),
        ),
      ],
    ),
  );
}
