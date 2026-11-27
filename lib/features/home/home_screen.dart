import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/financial_engine/cash_flow_engine.dart';
import '../../design/design.dart';
import '../expense/expense_entry.dart';
import 'home_providers.dart';
import 'todos.dart';
import 'upcoming.dart';
import 'widgets/breakdown.dart';
import 'widgets/free_amount.dart';
import 'widgets/month_picker.dart';
import 'widgets/projection_chart.dart';

/// Berrak Özet ekranı.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key, this.onAddExpense});

  final VoidCallback? onAddExpense;

  String _shortMonthTr(DateTime date) {
    final raw = DateFormat('MMM', 'tr_TR').format(date);
    if (raw.isEmpty) return raw;
    return '${raw[0].toUpperCase()}${raw.substring(1)}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.berrak;
    final isWide = MediaQuery.sizeOf(context).width >= BerrakBreakpoints.wide;
    final selectedMonth = ref.watch(selectedMonthProvider);
    final flowAsync = ref.watch(selectedMonthFlowProvider);
    final todosAsync = ref.watch(todosProvider);
    final upcomingAsync = ref.watch(upcomingProvider);
    final projectionAsync = ref.watch(projectionProvider);

    final bottomPadding = MediaQuery.paddingOf(context).bottom + 96;

    final topBar = _TopBar(
      selectedMonth: selectedMonth,
      onPrevious: () => ref.read(selectedMonthProvider.notifier).previous(),
      onNext: () => ref.read(selectedMonthProvider.notifier).next(),
      onSettings: () => context.push('/settings'),
    );

    final bodyContent = flowAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => SurfaceBox(
        padding: const EdgeInsets.all(16),
        child: Text(
          'Veriler yüklenemedi.',
          style: TextStyle(fontSize: 14, color: tokens.muted),
        ),
      ),
      data: (flow) {
        final todos = todosAsync.value ?? const <HomeTodo>[];
        final upcoming = upcomingAsync.value ?? const <UpcomingPayment>[];
        final projection = projectionAsync.value ?? const <MonthFlow>[];
        if (isWide) {
          return _WideHomeContent(
            flow: flow,
            todos: todos,
            upcoming: upcoming,
            projection: projection,
            shortMonth: _shortMonthTr,
          );
        }
        return _MobileHomeContent(
          flow: flow,
          todos: todos,
          upcoming: upcoming,
          projection: projection,
          shortMonth: _shortMonthTr,
          onAddExpense: onAddExpense ?? () => showExpenseEntry(context),
        );
      },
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
                    constraints: const BoxConstraints(maxWidth: 1120),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        topBar,
                        const SizedBox(height: 24),
                        bodyContent,
                      ],
                    ),
                  ),
                ),
              )
            : SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(20, 12, 20, bottomPadding),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    topBar,
                    const SizedBox(height: 20),
                    bodyContent,
                  ],
                ),
              ),
      ),
    );
  }
}

Future<void> _showBreakdownDialog(BuildContext context, MonthFlow flow) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Kapat',
    barrierColor: Colors.black.withValues(alpha: 0.32),
    transitionDuration: Duration.zero,
    pageBuilder: (dialogContext, _, _) {
      final tokens = dialogContext.berrak;
      return Dialog(
        backgroundColor: tokens.surf,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(BerrakRadius.box),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: BreakdownContent(flow: flow),
          ),
        ),
      );
    },
  );
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.selectedMonth,
    required this.onPrevious,
    required this.onNext,
    required this.onSettings,
  });

  final DateTime selectedMonth;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: MonthPicker(
              key: const Key('monthPicker'),
              month: selectedMonth,
              onPrevious: onPrevious,
              onNext: onNext,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Pressable(
          semanticLabel: 'Ayarlar',
          onTap: onSettings,
          child: const Padding(
            padding: EdgeInsets.all(4),
            child: PhIcon(Ph.userCircle, size: 28),
          ),
        ),
      ],
    );
  }
}

class _WideHomeContent extends StatelessWidget {
  const _WideHomeContent({
    required this.flow,
    required this.todos,
    required this.upcoming,
    required this.projection,
    required this.shortMonth,
  });

  final MonthFlow flow;
  final List<HomeTodo> todos;
  final List<UpcomingPayment> upcoming;
  final List<MonthFlow> projection;
  final String Function(DateTime) shortMonth;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: SurfaceBox(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FreeAmount(
                      key: const Key('freeAmount'),
                      flow: flow,
                      amountSize: 52,
                      onTap: () => _showBreakdownDialog(context, flow),
                    ),
                    const SizedBox(height: 20),
                    Divider(height: 1, thickness: 1, color: tokens.line),
                    const SizedBox(height: 16),
                    Text(
                      '12 aylık projeksiyon',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: tokens.muted,
                      ),
                    ),
                    const SizedBox(height: 4),
                    ProjectionChart(
                      key: const Key('projectionChart'),
                      months: projection,
                      onTap: () => context.go('/plan'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 20),
            Expanded(
              flex: 2,
              child: SurfaceBox(
                key: const Key('upcomingList'),
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SectionHeader('Yaklaşanlar'),
                    _UpcomingRows(
                      upcoming: upcoming,
                      shortMonth: shortMonth,
                      maxAmountWidth: 108,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        const SectionHeader('Bu ay yapılacaklar'),
        SurfaceBox(
          key: const Key('todoList'),
          child: _TodoRows(todos: todos),
        ),
      ],
    );
  }
}

class _MobileHomeContent extends StatelessWidget {
  const _MobileHomeContent({
    required this.flow,
    required this.todos,
    required this.upcoming,
    required this.projection,
    required this.shortMonth,
    required this.onAddExpense,
  });

  final MonthFlow flow;
  final List<HomeTodo> todos;
  final List<UpcomingPayment> upcoming;
  final List<MonthFlow> projection;
  final String Function(DateTime) shortMonth;
  final VoidCallback onAddExpense;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FreeAmount(
          key: const Key('freeAmount'),
          flow: flow,
          onTap: () => showBreakdownSheet(context, flow),
        ),
        const SizedBox(height: 20),
        _AddExpenseButton(onTap: onAddExpense),
        const SizedBox(height: 28),
        const SectionHeader('Bu ay yapılacaklar'),
        SurfaceBox(
          key: const Key('todoList'),
          child: _TodoRows(todos: todos),
        ),
        const SizedBox(height: 24),
        const SectionHeader('Yaklaşanlar'),
        SurfaceBox(
          key: const Key('upcomingList'),
          child: _UpcomingRows(upcoming: upcoming, shortMonth: shortMonth),
        ),
        const SizedBox(height: 24),
        const SectionHeader('12 aylık projeksiyon'),
        ProjectionChart(
          key: const Key('projectionChart'),
          months: projection,
          onTap: () => context.go('/plan'),
        ),
      ],
    );
  }
}

class _TodoRows extends StatelessWidget {
  const _TodoRows({required this.todos});

  final List<HomeTodo> todos;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    if (todos.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Text(
          'Bu ay yapılacak bir şey yok.',
          style: TextStyle(fontSize: 14, color: tokens.muted),
        ),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < todos.length; i++)
          RowTile(
            title: todos[i].title,
            subtitle: todos[i].subtitle,
            amount: todos[i].amountKurus != null
                ? _RowAmount(todos[i].amountKurus!)
                : null,
            trailing: PhIcon(Ph.caretRight, size: 16, color: tokens.muted),
            divider: i < todos.length - 1,
            onTap: () => context.go(todos[i].route),
          ),
      ],
    );
  }
}

class _UpcomingRows extends StatelessWidget {
  const _UpcomingRows({
    required this.upcoming,
    required this.shortMonth,
    this.maxAmountWidth = 140,
  });

  final List<UpcomingPayment> upcoming;
  final String Function(DateTime) shortMonth;
  final double maxAmountWidth;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    if (upcoming.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Text(
          'Önümüzdeki 14 günde ödeme yok.',
          style: TextStyle(fontSize: 14, color: tokens.muted),
        ),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < upcoming.length; i++)
          RowTile(
            leading: DateCell(
              upcoming[i].date.day,
              shortMonth(upcoming[i].date),
            ),
            title: upcoming[i].title,
            amount: _RowAmount(
              upcoming[i].amountKurus,
              maxWidth: maxAmountWidth,
            ),
            divider: i < upcoming.length - 1,
            onTap: () => context.go(upcoming[i].route),
          ),
      ],
    );
  }
}

class _AddExpenseButton extends StatelessWidget {
  const _AddExpenseButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    return Pressable(
      key: const Key('addExpenseButton'),
      semanticLabel: 'Harcama gir',
      onTap: onTap,
      child: Container(
        height: 52,
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: tokens.accent,
          borderRadius: BorderRadius.circular(BerrakRadius.button),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            PhIcon(PhBold.plus, size: 18, color: tokens.onAccent),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                'Harcama gir',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: tokens.onAccent,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RowAmount extends StatelessWidget {
  const _RowAmount(this.kurus, {this.maxWidth = 140});

  final int kurus;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerRight,
        child: MoneyText(kurus, size: 15, weight: FontWeight.w600),
      ),
    );
  }
}
