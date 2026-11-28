import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/database/app_database.dart';
import '../../core/database/database_provider.dart';
import '../../design/design.dart';
import '../expense/expense_actions.dart';
import '../expense/expense_entry.dart';
import '../home/home_providers.dart';
import '../home/widgets/month_picker.dart';
import 'logic/calendar_marks.dart';
import 'moves_screen.dart';

const _weekdayLabels = ['Pt', 'Sa', 'Ça', 'Pe', 'Cu', 'Ct', 'Pz'];

const _markOrder = [
  MarkKind.income,
  MarkKind.subscription,
  MarkKind.cardPayment,
  MarkKind.statementClosing,
];

Color _markColor(BerrakColors tokens, MarkKind kind) {
  return switch (kind) {
    MarkKind.income => tokens.income,
    MarkKind.subscription => tokens.subscription,
    MarkKind.cardPayment => tokens.debt,
    MarkKind.statementClosing => tokens.muted,
  };
}

/// Berrak Takvim ekranı (`/money/calendar`).
class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  late DateTime _month;
  late int _selectedDay;
  final Set<String> _dismissedIds = <String>{};

  @override
  void initState() {
    super.initState();
    final today = ref.read(todayProvider);
    _month = DateTime(today.year, today.month, 1);
    _selectedDay = today.day;
  }

  void _selectMonth(DateTime nextMonth) {
    final today = ref.read(todayProvider);
    final isTodayMonth =
        nextMonth.year == today.year && nextMonth.month == today.month;
    setState(() {
      _month = nextMonth;
      _selectedDay = isTodayMonth ? today.day : 1;
    });
  }

  void _previousMonth() {
    _selectMonth(DateTime(_month.year, _month.month - 1, 1));
  }

  void _nextMonth() {
    _selectMonth(DateTime(_month.year, _month.month + 1, 1));
  }

  void _handleDelete(Transaction tx) {
    final db = ref.read(databaseProvider);
    final saved = savedExpenseOf(tx);
    setState(() {
      _dismissedIds.add(tx.id);
    });
    unawaited(deleteExpense(db, saved));
    showUndoToast(
      context,
      message: 'Silindi',
      onUndo: () {
        if (mounted) {
          setState(() {
            _dismissedIds.remove(tx.id);
          });
        }
        unawaited(restoreExpense(db, saved));
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    final isWide = MediaQuery.sizeOf(context).width >= BerrakBreakpoints.wide;
    final bottomPadding = MediaQuery.paddingOf(context).bottom + 96;

    final today = ref.watch(todayProvider);
    final rules =
        ref.watch(recurringRulesStreamProvider).value ??
        const <RecurringRule>[];
    final cards =
        ref.watch(creditCardsStreamProvider).value ??
        const <(Account, CreditCardProfile)>[];
    final monthTxs =
        ref.watch(monthTransactionsProvider(_month)).value ??
        const <Transaction>[];
    final accounts =
        ref.watch(accountsStreamProvider).value ?? const <Account>[];
    final accountById = {for (final a in accounts) a.id: a};

    final marksByDay = marksForMonth(_month, rules: rules, cards: cards);

    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final selectedDay = _selectedDay.clamp(1, daysInMonth);
    final selectedDate = DateTime(_month.year, _month.month, selectedDay);

    final dayMarks = marksByDay[selectedDay] ?? const <DayMark>[];
    final dayTxs = [
      for (final tx in monthTxs)
        if (tx.deletedAt == null &&
            !_dismissedIds.contains(tx.id) &&
            tx.occurredAt.year == _month.year &&
            tx.occurredAt.month == _month.month &&
            tx.occurredAt.day == selectedDay)
          tx,
    ]..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));

    final isCurrentMonth =
        _month.year == today.year && _month.month == today.month;

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CalendarTopBar(
          month: _month,
          onBack: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/money');
            }
          },
          onPreviousMonth: _previousMonth,
          onNextMonth: _nextMonth,
        ),
        const SizedBox(height: 16),
        SurfaceBox(
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
          child: _MonthGrid(
            month: _month,
            todayDay: isCurrentMonth ? today.day : null,
            selectedDay: selectedDay,
            marksByDay: marksByDay,
            onSelectDay: (day) => setState(() => _selectedDay = day),
          ),
        ),
        const SizedBox(height: 12),
        const _CalendarLegend(),
        const SizedBox(height: 20),
        _SelectedDayDetails(
          date: selectedDate,
          marks: dayMarks,
          transactions: dayTxs,
          accountById: accountById,
          onTapExpense: (tx) => showExpenseEntry(context, edit: tx),
          onDelete: _handleDelete,
        ),
      ],
    );

    return Scaffold(
      backgroundColor: tokens.bg,
      body: SafeArea(
        bottom: false,
        child: isWide
            ? SingleChildScrollView(
                padding: const EdgeInsets.all(32),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 840),
                    child: content,
                  ),
                ),
              )
            : SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(20, 12, 20, bottomPadding),
                child: content,
              ),
      ),
    );
  }
}

class _CalendarTopBar extends StatelessWidget {
  const _CalendarTopBar({
    required this.month,
    required this.onBack,
    required this.onPreviousMonth,
    required this.onNextMonth,
  });

  final DateTime month;
  final VoidCallback onBack;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    return Row(
      children: [
        Pressable(
          semanticLabel: 'Geri',
          onTap: onBack,
          child: const Padding(
            padding: EdgeInsets.all(4),
            child: PhIcon(Ph.caretLeft, size: 22),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            'Takvim',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: tokens.text,
            ),
          ),
        ),
        const SizedBox(width: 4),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 176),
          child: MonthPicker(
            month: month,
            onPrevious: onPreviousMonth,
            onNext: onNextMonth,
          ),
        ),
      ],
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.month,
    required this.todayDay,
    required this.selectedDay,
    required this.marksByDay,
    required this.onSelectDay,
  });

  final DateTime month;
  final int? todayDay;
  final int selectedDay;
  final Map<int, List<DayMark>> marksByDay;
  final ValueChanged<int> onSelectDay;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    final firstDay = DateTime(month.year, month.month, 1);
    final leadingBlanks = firstDay.weekday - 1; // Monday = 1 -> 0 blanks
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final totalCells = leadingBlanks + daysInMonth;
    final rowCount = (totalCells + 6) ~/ 7;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            for (final label in _weekdayLabels)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: tokens.muted,
                    ),
                  ),
                ),
              ),
          ],
        ),
        for (var row = 0; row < rowCount; row++)
          Row(
            children: [
              for (var col = 0; col < 7; col++)
                Expanded(
                  child: _buildCell(
                    context,
                    cellIndex: row * 7 + col,
                    leadingBlanks: leadingBlanks,
                    daysInMonth: daysInMonth,
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Widget _buildCell(
    BuildContext context, {
    required int cellIndex,
    required int leadingBlanks,
    required int daysInMonth,
  }) {
    final day = cellIndex - leadingBlanks + 1;
    if (day < 1 || day > daysInMonth) {
      return const SizedBox(height: 48);
    }

    final dayMarks = marksByDay[day] ?? const <DayMark>[];
    final kindsPresent = [
      for (final kind in _markOrder)
        if (dayMarks.any((m) => m.kind == kind)) kind,
    ];

    return _CalendarDayCell(
      key: Key('calendarDay_$day'),
      day: day,
      isToday: day == todayDay,
      isSelected: day == selectedDay,
      markKinds: kindsPresent,
      onTap: () => onSelectDay(day),
    );
  }
}

class _CalendarDayCell extends StatelessWidget {
  const _CalendarDayCell({
    super.key,
    required this.day,
    required this.isToday,
    required this.isSelected,
    required this.markKinds,
    required this.onTap,
  });

  final int day;
  final bool isToday;
  final bool isSelected;
  final List<MarkKind> markKinds;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    final highlighted = isToday || isSelected;

    return Pressable(
      onTap: onTap,
      semanticLabel: '$day',
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isToday ? tokens.accentSoft : null,
                  border: isSelected
                      ? Border.all(color: tokens.accent, width: 1.5)
                      : null,
                ),
                child: Text(
                  '$day',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: highlighted ? FontWeight.w600 : FontWeight.w500,
                    color: highlighted ? tokens.accent : tokens.text,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(height: 4),
              SizedBox(
                height: 6,
                child: markKinds.isEmpty
                    ? null
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var i = 0; i < markKinds.length; i++) ...[
                            if (i > 0) const SizedBox(width: 2),
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: _markColor(tokens, markKinds[i]),
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CalendarLegend extends StatelessWidget {
  const _CalendarLegend();

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    const entries = [
      (MarkKind.income, 'Gelir'),
      (MarkKind.subscription, 'Abonelik'),
      (MarkKind.cardPayment, 'Kart ödemesi'),
      (MarkKind.statementClosing, 'Kesim'),
    ];

    return Wrap(
      spacing: 16,
      runSpacing: 8,
      children: [
        for (final (kind, label) in entries)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: _markColor(tokens, kind),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(fontSize: 12, color: tokens.muted),
              ),
            ],
          ),
      ],
    );
  }
}

class _SelectedDayDetails extends StatelessWidget {
  const _SelectedDayDetails({
    required this.date,
    required this.marks,
    required this.transactions,
    required this.accountById,
    required this.onTapExpense,
    required this.onDelete,
  });

  final DateTime date;
  final List<DayMark> marks;
  final List<Transaction> transactions;
  final Map<String, Account> accountById;
  final ValueChanged<Transaction> onTapExpense;
  final ValueChanged<Transaction> onDelete;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    final dayLabel = DateFormat('d MMMM EEEE', 'tr_TR').format(date);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            dayLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: tokens.muted,
            ),
          ),
        ),
        if (marks.isEmpty && transactions.isEmpty)
          SurfaceBox(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            child: Text(
              'Bu günde kayıt yok.',
              style: TextStyle(fontSize: 14, color: tokens.muted),
            ),
          )
        else
          DecoratedBox(
            decoration: BoxDecoration(
              color: tokens.surf,
              borderRadius: BorderRadius.circular(BerrakRadius.box),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(BerrakRadius.box),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < marks.length; i++)
                    _MarkRow(
                      mark: marks[i],
                      divider:
                          i < marks.length - 1 || transactions.isNotEmpty,
                    ),
                  for (var i = 0; i < transactions.length; i++)
                    MoveRow(
                      tx: transactions[i],
                      accountName:
                          accountById[transactions[i].accountId]?.name,
                      divider: i < transactions.length - 1,
                      onTap: transactions[i].type == 'expense'
                          ? () => onTapExpense(transactions[i])
                          : null,
                      onDelete: () => onDelete(transactions[i]),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _MarkRow extends StatelessWidget {
  const _MarkRow({required this.mark, required this.divider});

  final DayMark mark;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    final color = _markColor(tokens, mark.kind);
    final subtitle = switch (mark.kind) {
      MarkKind.income => 'Gelir',
      MarkKind.subscription => 'Abonelik',
      MarkKind.cardPayment => null,
      MarkKind.statementClosing => null,
    };

    Widget? amountWidget;
    if (mark.amountKurus != null) {
      final isIncome = mark.kind == MarkKind.income;
      final amountColor = switch (mark.kind) {
        MarkKind.income => tokens.income,
        MarkKind.cardPayment => tokens.debt,
        MarkKind.subscription => tokens.text,
        MarkKind.statementClosing => tokens.muted,
      };
      amountWidget = ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 132),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: MoneyText(
            mark.amountKurus!,
            size: 15,
            weight: FontWeight.w600,
            color: amountColor,
            showSign: isIncome,
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: RowTile(
        leading: SizedBox(
          width: 36,
          height: 36,
          child: Center(
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
          ),
        ),
        title: mark.title,
        subtitle: subtitle,
        amount: amountWidget,
        divider: divider,
      ),
    );
  }
}
