import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../app/today.dart';
import '../../design/design.dart';
import '../../data/db/database.dart';
import '../recurring/pending_page.dart';
import '../recurring/recurring_model.dart';
import '../recurring/upcoming.dart';
import '../../domain/ledger.dart';
import '../../domain/year_month.dart';
import '../ledger/entry_sheet.dart';
import '../ledger/ledger_model.dart';
import '../ledger/month_picker.dart';
import '../ledger/move_row.dart';
import '../screen_frame.dart';
import '../wallet/wallet_ui.dart';
import 'move_groups.dart';

enum _SearchScope { month, all }

class MovesScreen extends ConsumerStatefulWidget {
  const MovesScreen({super.key});

  @override
  ConsumerState<MovesScreen> createState() => _MovesScreenState();
}

class _MovesScreenState extends ConsumerState<MovesScreen> {
  final _queryController = TextEditingController();
  String _query = '';
  _SearchScope _scope = _SearchScope.month;
  MoveFilter _filter = MoveFilter.all;

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    setState(() {
      _query = value;
      if (value.trim().isEmpty) _scope = _SearchScope.month;
    });
  }

  void _clearQueryOnly() {
    _queryController.clear();
    setState(() {
      _query = '';
      _scope = _SearchScope.month;
    });
  }

  void _clearQueryAndFilter() {
    _queryController.clear();
    setState(() {
      _query = '';
      _scope = _SearchScope.month;
      _filter = MoveFilter.all;
    });
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(prefsProvider);
    final today = ref.watch(todayProvider);
    final viewed = ref.watch(viewedMonthProvider);
    final (:first, :last) = ref.watch(monthRangeProvider);
    final ledger = ref.watch(monthLedgerProvider(viewed)).value;
    final lookup = ref.watch(lookupProvider).value;

    final pending = ref.watch(pendingProvider).value ?? const <Movement>[];
    final ruleViews = ref.watch(ruleViewsProvider);

    final hasQuery = _query.trim().isNotEmpty;
    final scopeAll = hasQuery && _scope == _SearchScope.all;
    final allMoves = scopeAll ? ref.watch(allMovesProvider).value : null;

    List<MoveGroup>? groups;
    if (scopeAll) {
      if (allMoves != null && lookup != null) {
        final filtered =
            <MoveView>[
                  for (final m in allMoves)
                    if (isShown(m, today)) moveView(m, lookup),
                  for (final m in pending) moveView(m, lookup),
                ]
                .where(
                  (v) =>
                      matchesFilter(v, _filter) &&
                      matchesQuery(v, _query, lookup),
                )
                .toList();
        groups = groupByMonth(filtered);
      }
    } else if (ledger != null && lookup != null) {
      final filtered = [
        for (final v in [
          ...ledger.moves,
          for (final m in pending)
            if (viewed.contains(m.date)) moveView(m, lookup),
        ])
          if (matchesFilter(v, _filter) &&
              (!hasQuery || matchesQuery(v, _query, lookup)))
            v,
      ];
      groups = groupByDay(filtered, today);
    }

    final totals = ledger?.totals ?? const MonthTotals();
    final isCurrentMonth = viewed == YearMonth.of(today);
    final upcoming =
        isCurrentMonth &&
            !hasQuery &&
            (_filter == MoveFilter.all || _filter == MoveFilter.recurring)
        ? upcomingRules(ruleViews, today)
        : const <RuleView>[];

    return ScreenFrame(
      children: [
        Row(
          children: [
            const Expanded(child: ScreenTitle('Hareketler')),
            const SizedBox(width: 8),
            MIconButton(
              icon: Lu.plus,
              label: 'Hareket ekle',
              onPressed: () => openEntry(context),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _MonthBar(
          title: viewed.title,
          totals: totals,
          prefs: prefs,
          onPrev: viewed > first
              ? () => ref.read(selectedMonthProvider.notifier).step(-1)
              : null,
          onNext: viewed < last
              ? () => ref.read(selectedMonthProvider.notifier).step(1)
              : null,
          onPick: () => openMonthPicker(context),
        ),
        const SizedBox(height: 8),
        _SearchField(
          controller: _queryController,
          hasText: _query.isNotEmpty,
          onChanged: _onQueryChanged,
          onClear: _clearQueryOnly,
        ),
        if (hasQuery) ...[
          const SizedBox(height: 10),
          MSegmented<_SearchScope>(
            semanticLabel: 'Arama kapsamı',
            segments: const [
              MSegment(_SearchScope.month, 'Bu ay'),
              MSegment(_SearchScope.all, 'Tüm zamanlar'),
            ],
            value: _scope,
            onChanged: (v) => setState(() => _scope = v),
          ),
        ],
        const SizedBox(height: 10),
        MSegmented<MoveFilter>(
          semanticLabel: 'Filtre',
          segments: const [
            MSegment(MoveFilter.all, 'Tümü'),
            MSegment(MoveFilter.expense, 'Gider'),
            MSegment(MoveFilter.income, 'Gelir'),
            MSegment(MoveFilter.recurring, 'Tekrarlayan'),
          ],
          value: _filter,
          onChanged: (v) => setState(() => _filter = v),
        ),
        const SizedBox(height: 4),
        if (upcoming.isNotEmpty) UpcomingGroup(rules: upcoming),
        if (groups != null && groups.isEmpty && upcoming.isEmpty)
          _buildEmpty(
            context,
            hasQuery: hasQuery,
            isCurrentMonth: isCurrentMonth,
          )
        else if (groups != null)
          for (final g in groups) ...[
            _GroupHeader(
              label: g.label,
              expenseKurus: g.expenseKurus,
              prefs: prefs,
            ),
            MoveList([
              for (final v in g.items)
                MoveRow(view: v, onTap: () => openRecord(context, v.move)),
            ]),
          ],
      ],
    );
  }

  Widget _buildEmpty(
    BuildContext context, {
    required bool hasQuery,
    required bool isCurrentMonth,
  }) {
    if (hasQuery) {
      return EmptyState(
        message: 'Eşleşen hareket yok.',
        actionLabel: 'Aramayı temizle',
        onAction: _clearQueryAndFilter,
      );
    }
    if (_filter == MoveFilter.expense) {
      return EmptyState(
        message: 'Bu ayda gider yok.',
        actionLabel: 'Tümünü göster',
        onAction: () => setState(() => _filter = MoveFilter.all),
      );
    }
    if (_filter == MoveFilter.recurring) {
      return EmptyState(
        message: 'Bu ayda tekrarlayan kayıt yok.',
        actionLabel: 'Tümünü göster',
        onAction: () => setState(() => _filter = MoveFilter.all),
      );
    }
    if (_filter == MoveFilter.income) {
      return EmptyState(
        message: 'Bu ayda gelir yok.',
        actionLabel: 'Tümünü göster',
        onAction: () => setState(() => _filter = MoveFilter.all),
      );
    }
    return EmptyState(
      message: 'Bu ayda kayıt yok.',
      actionLabel: isCurrentMonth ? 'Gider ekle' : null,
      onAction: isCurrentMonth ? () => openEntry(context) : null,
    );
  }
}

class _MonthBar extends StatelessWidget {
  const _MonthBar({
    required this.title,
    required this.totals,
    required this.prefs,
    required this.onPrev,
    required this.onNext,
    required this.onPick,
  });

  final String title;
  final MonthTotals totals;
  final AppPrefs prefs;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return LayoutBuilder(
      builder: (context, box) => Row(
        children: [
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _MonthArrow(
                      icon: Lu.chevronLeft,
                      label: 'Önceki ay',
                      onTap: onPrev,
                    ),
                    const SizedBox(width: 1),
                    _MonthButton(label: title, onTap: onPick),
                    const SizedBox(width: 1),
                    _MonthArrow(
                      icon: Lu.chevronRight,
                      label: 'Sonraki ay',
                      onTap: onNext,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: box.maxWidth * 0.42),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerEnd,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    prefs.money(-totals.expense),
                    maxLines: 1,
                    style: walletText(
                      context,
                      12,
                      weight: FontWeight.w600,
                      color: c.muted,
                    ),
                  ),
                  Text(
                    prefs.money(totals.income, plusSign: true),
                    maxLines: 1,
                    style: walletText(context, 12, color: c.income),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthArrow extends StatelessWidget {
  const _MonthArrow({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Opacity(
      opacity: onTap == null ? 0.35 : 1,
      child: Pressable(
        semanticLabel: label,
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: SizedBox.square(
          dimension: 44,
          child: Center(
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: c.card,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: c.line),
              ),
              child: Center(child: Icon(icon, size: 16, color: c.text)),
            ),
          ),
        ),
      ),
    );
  }
}

class _MonthButton extends StatelessWidget {
  const _MonthButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Pressable(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
        child: Center(
          child: Container(
            constraints: const BoxConstraints(minHeight: 34),
            padding: const EdgeInsets.fromLTRB(12, 6, 10, 6),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: c.line),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  style: walletText(context, 14, weight: FontWeight.w500),
                ),
                const SizedBox(width: 6),
                ExcludeSemantics(
                  child: Icon(Lu.chevronDown, size: 14, color: c.muted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.hasText,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final bool hasText;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = Theme.of(context).textTheme.bodyMedium!
        .copyWith(fontSize: 15, color: c.text);
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.field),
          borderSide: BorderSide(color: color, width: width),
        );

    return Semantics(
      label: 'Hareket ara',
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        style: style,
        decoration: InputDecoration(
          hintText: 'migros, yemek, maximum…',
          hintStyle: style.copyWith(color: c.muted),
          filled: true,
          fillColor: c.card,
          isDense: true,
          constraints: const BoxConstraints(minHeight: 42),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 10,
          ),
          prefixIcon: ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.only(left: 12, right: 8),
              child: Icon(Lu.search, size: 16, color: c.muted),
            ),
          ),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 36,
            minHeight: 42,
          ),
          suffixIcon: hasText
              ? Pressable(
                  semanticLabel: 'Aramayı temizle',
                  borderRadius: BorderRadius.circular(10),
                  onTap: onClear,
                  child: SizedBox(
                    width: 44,
                    height: 42,
                    child: Center(child: Icon(Lu.x, size: 16, color: c.muted)),
                  ),
                )
              : null,
          suffixIconConstraints: const BoxConstraints(
            minWidth: 44,
            minHeight: 42,
          ),
          enabledBorder: border(c.line),
          focusedBorder: border(c.accent, 2),
        ),
      ),
    );
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({
    required this.label,
    required this.expenseKurus,
    required this.prefs,
  });

  final String label;
  final int expenseKurus;
  final AppPrefs prefs;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 16, 2, 7),
      child: LayoutBuilder(
        builder: (context, box) => Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: walletText(
                  context,
                  12,
                  weight: FontWeight.w600,
                  color: c.muted,
                ),
              ),
            ),
            if (expenseKurus > 0) ...[
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: box.maxWidth * 0.45),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerEnd,
                  child: Text(
                    prefs.money(-expenseKurus),
                    maxLines: 1,
                    style: walletText(context, 12, color: c.muted),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
