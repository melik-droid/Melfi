import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/financial_engine/cash_flow_engine.dart';
import '../../design/design.dart';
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
    final selectedMonth = ref.watch(selectedMonthProvider);
    final flowAsync = ref.watch(selectedMonthFlowProvider);
    final todosAsync = ref.watch(todosProvider);
    final upcomingAsync = ref.watch(upcomingProvider);
    final projectionAsync = ref.watch(projectionProvider);

    final bottomPadding = MediaQuery.paddingOf(context).bottom + 96;

    return Scaffold(
      backgroundColor: tokens.bg,
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 12, 20, bottomPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: MonthPicker(
                        key: const Key('monthPicker'),
                        month: selectedMonth,
                        onPrevious: () => ref
                            .read(selectedMonthProvider.notifier)
                            .previous(),
                        onNext: () =>
                            ref.read(selectedMonthProvider.notifier).next(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Pressable(
                    semanticLabel: 'Ayarlar',
                    onTap: () => context.push('/settings'),
                    child: const Padding(
                      padding: EdgeInsets.all(4),
                      child: PhIcon(Ph.userCircle, size: 28),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              flowAsync.when(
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
                data: (flow) => _HomeContent(
                  flow: flow,
                  todos: todosAsync.value ?? const <HomeTodo>[],
                  upcoming: upcomingAsync.value ?? const <UpcomingPayment>[],
                  projection: projectionAsync.value ?? const <MonthFlow>[],
                  shortMonth: _shortMonthTr,
                  onAddExpense: onAddExpense ?? () {},
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeContent extends StatelessWidget {
  const _HomeContent({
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
    final tokens = context.berrak;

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
          child: todos.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'Bu ay yapılacak bir şey yok.',
                    style: TextStyle(fontSize: 14, color: tokens.muted),
                  ),
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < todos.length; i++)
                      RowTile(
                        title: todos[i].title,
                        subtitle: todos[i].subtitle,
                        amount: todos[i].amountKurus != null
                            ? _RowAmount(todos[i].amountKurus!)
                            : null,
                        trailing: PhIcon(
                          Ph.caretRight,
                          size: 16,
                          color: tokens.muted,
                        ),
                        divider: i < todos.length - 1,
                        onTap: () => context.go(todos[i].route),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 24),
        const SectionHeader('Yaklaşanlar'),
        SurfaceBox(
          key: const Key('upcomingList'),
          child: upcoming.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'Önümüzdeki 14 günde ödeme yok.',
                    style: TextStyle(fontSize: 14, color: tokens.muted),
                  ),
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < upcoming.length; i++)
                      RowTile(
                        leading: DateCell(
                          upcoming[i].date.day,
                          shortMonth(upcoming[i].date),
                        ),
                        title: upcoming[i].title,
                        amount: _RowAmount(upcoming[i].amountKurus),
                        divider: i < upcoming.length - 1,
                        onTap: () => context.go(upcoming[i].route),
                      ),
                  ],
                ),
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
  const _RowAmount(this.kurus);

  final int kurus;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 140),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerRight,
        child: MoneyText(kurus, size: 15, weight: FontWeight.w600),
      ),
    );
  }
}
