import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/database/app_database.dart';
import '../../core/database/database_provider.dart';
import '../../core/financial_engine/debt_plan.dart';
import '../../core/financial_engine/debt_strategy_engine.dart';
import '../../core/utils/money.dart';
import '../../design/design.dart';
import '../home/home_providers.dart';
import 'card_detail_screen.dart';
import 'card_form.dart';
import 'debt_providers.dart';
import 'widgets/add_debt_sheet.dart';
import 'widgets/payoff_chart.dart';
import 'widgets/wallet_stack.dart';

/// Berrak Borç ekranı (`/debt`).
class DebtScreen extends ConsumerStatefulWidget {
  const DebtScreen({super.key});

  @override
  ConsumerState<DebtScreen> createState() => _DebtScreenState();
}

class _DebtScreenState extends ConsumerState<DebtScreen> {
  static const int _extraStepKurus = 25000;
  static const int _minSliderMaxKurus = 500000;

  String? _selectedCardId;
  int? _draggingExtraKurus;

  String _capitalizeTr(String value) {
    if (value.isEmpty) return value;
    return '${value[0].toUpperCase()}${value.substring(1)}';
  }

  String _debtFreeLabel(DebtStrategyResult plan, DateTime today, int total) {
    if (total <= 0) return 'Borçsuz';
    if (plan.reachedCap) return 'Borçsuz: 30 yıldan uzun';
    final free = debtFreeDate(plan, today);
    if (free == null) return 'Borçsuz: 30 yıldan uzun';
    final monthYear = _capitalizeTr(DateFormat('MMMM yyyy', 'tr_TR').format(free));
    return 'Borçsuz $monthYear';
  }

  String _shortMonthYear(DateTime date) {
    return _capitalizeTr(DateFormat('MMM yyyy', 'tr_TR').format(date));
  }

  String _kindLabel(DebtKind kind) => switch (kind) {
    DebtKind.card => 'Kart',
    DebtKind.loan => 'Kredi',
    DebtKind.kmh => 'KMH',
    DebtKind.personal => 'Kişisel borç',
  };

  String _formatPolicyRate(double rate) {
    final pct = rate <= 1.0 ? rate * 100 : rate;
    return '%${NumberFormat('0.##', 'tr_TR').format(pct)}';
  }

  String? _resolveSelectedCardId(List<(Account, CreditCardProfile)> cards) {
    if (cards.isEmpty) return null;
    if (_selectedCardId != null) {
      for (final pair in cards) {
        if (pair.$1.id == _selectedCardId) return _selectedCardId;
      }
    }
    return cards.first.$1.id;
  }

  int _sliderMaxKurus({
    required List<RecurringRule> rules,
    required int currentExtraKurus,
  }) {
    var incomeSum = 0;
    for (final rule in rules) {
      if (rule.isActive && rule.deletedAt == null && rule.kind == 'income') {
        incomeSum += rule.amountKurus;
      }
    }
    final rawMax = math.max(_minSliderMaxKurus, incomeSum ~/ 2);
    final baseMax =
        ((rawMax + _extraStepKurus - 1) ~/ _extraStepKurus) * _extraStepKurus;
    final neededForCurrent =
        ((currentExtraKurus + _extraStepKurus - 1) ~/ _extraStepKurus) *
        _extraStepKurus;
    return math.max(baseMax, neededForCurrent);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    final isWide = MediaQuery.sizeOf(context).width >= BerrakBreakpoints.wide;
    final today = ref.watch(todayProvider);
    final policyRate = ref.watch(policyRateProvider);
    final cardsAsync = ref.watch(creditCardsStreamProvider);
    final rulesAsync = ref.watch(recurringRulesStreamProvider);
    final settingsAsync = ref.watch(debtSettingsProvider);
    final debtsAsync = ref.watch(planDebtsProvider);
    final planAsync = ref.watch(debtPlanProvider);
    final comparisonAsync = ref.watch(debtComparisonProvider);

    final cards = cardsAsync.value ?? const <(Account, CreditCardProfile)>[];
    final rules = rulesAsync.value ?? const <RecurringRule>[];
    final bottomPadding = MediaQuery.paddingOf(context).bottom + 96;

    final header = _DebtHeader(
      policyRateText: policyRate != null ? _formatPolicyRate(policyRate) : null,
      onSettings: () => context.push('/settings'),
    );

    final isInitialLoading =
        (debtsAsync.isLoading && !debtsAsync.hasValue) ||
        (planAsync.isLoading && !planAsync.hasValue) ||
        (settingsAsync.isLoading && !settingsAsync.hasValue);

    final hasError =
        debtsAsync.hasError || planAsync.hasError || settingsAsync.hasError;

    Widget buildBody() {
      if (hasError) {
        return SurfaceBox(
          padding: const EdgeInsets.all(16),
          child: Text(
            'Veriler yüklenemedi.',
            style: TextStyle(fontSize: 14, color: tokens.muted),
          ),
        );
      }
      if (isInitialLoading) {
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 48),
          child: Center(child: CircularProgressIndicator()),
        );
      }

      final debts = debtsAsync.value ?? const <PlanDebt>[];
      final settings = settingsAsync.value ?? const DebtSettings();
      final plan =
          planAsync.value ??
          DebtStrategyResult(
            strategy: settings.strategy,
            totalMonths: 0,
            totalInterestPaidKurus: 0,
            totalPaidKurus: 0,
            milestones: const [],
            reachedCap: false,
          );
      final comparison = comparisonAsync.value;

      final totalDebtKurus = debts.fold<int>(
        0,
        (sum, d) => sum + d.item.balanceKurus,
      );
      final minimumSumKurus = debts.fold<int>(
        0,
        (sum, d) => sum + d.item.minimumPaymentKurus,
      );
      final sliderMax = _sliderMaxKurus(
        rules: rules,
        currentExtraKurus: settings.extraKurus,
      );
      final displayedExtra = (_draggingExtraKurus ?? settings.extraKurus).clamp(
        0,
        sliderMax,
      );
      final monthlyTotalKurus = minimumSumKurus + displayedExtra;
      final savingsKurus = comparison?.avalancheInterestSavingsKurus ?? 0;

      final debtById = {for (final d in debts) d.id: d};
      final milestoneById = {for (final m in plan.milestones) m.debtId: m};
      final orderedDebts = <PlanDebt>[
        for (final m in plan.milestones)
          if (debtById[m.debtId] != null) debtById[m.debtId]!,
        for (final d in debts)
          if (!milestoneById.containsKey(d.id)) d,
      ];

      final mainColumn = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _TotalDebtSummary(
            totalDebtKurus: totalDebtKurus,
            debtFreeText: _debtFreeLabel(plan, today, totalDebtKurus),
          ),
          // With no debt there is nothing to pay off; an empty chart with a
          // flat line only adds noise.
          if (totalDebtKurus > 0) ...[
            const SizedBox(height: 16),
            PayoffChart(
              key: const Key('payoffChart'),
              initialBalanceKurus: totalDebtKurus,
              balanceByMonth: plan.balanceByMonth,
              today: today,
              reachedCap: plan.reachedCap,
            ),
          ],
          const SizedBox(height: 24),
          if (cards.isNotEmpty) ...[
            WalletStack(
              cards: cards,
              today: today,
              onFrontChanged: isWide
                  ? (id) => setState(() => _selectedCardId = id)
                  : null,
              onOpen: (id) {
                if (isWide) {
                  setState(() => _selectedCardId = id);
                } else {
                  context.push('/debt/card/$id');
                }
              },
            ),
            const SizedBox(height: 14),
          ] else ...[
            SurfaceBox(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
              child: Text(
                'Henüz kredi kartı eklenmedi.',
                style: TextStyle(fontSize: 14, color: tokens.muted),
              ),
            ),
            const SizedBox(height: 12),
          ],
          SizedBox(
            height: 46,
            width: double.infinity,
            child: OutlinedButton(
              key: const Key('addCardButton'),
              onPressed: () => showCardForm(context),
              style: OutlinedButton.styleFrom(
                backgroundColor: tokens.surf,
                foregroundColor: tokens.text,
                side: BorderSide(color: tokens.line),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(BerrakRadius.button),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  PhIcon(Ph.plus, size: 16, color: tokens.text),
                  const SizedBox(width: 8),
                  const Text(
                    'Kart ekle',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 28),
          const SectionHeader('Kapatma planı'),
          SurfaceBox(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _StrategySegmentedControl(
                  selected: settings.strategy,
                  onSelect: (strategy) {
                    unawaited(setDebtStrategy(ref, strategy));
                  },
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Aylık ek ödeme',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: tokens.text,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      MoneyUtils.formatKurus(
                        displayedExtra,
                        compactDecimalsIfZero: true,
                      ),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: tokens.text,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: tokens.accent,
                    inactiveTrackColor: tokens.line,
                    thumbColor: tokens.accent,
                    overlayColor: tokens.accent.withValues(alpha: 0.14),
                    trackHeight: 4,
                  ),
                  child: Slider(
                    key: const Key('debtExtraSlider'),
                    value: displayedExtra.toDouble(),
                    min: 0,
                    max: sliderMax.toDouble(),
                    divisions: math.max(1, sliderMax ~/ _extraStepKurus),
                    onChanged: (raw) {
                      final snapped =
                          ((raw / _extraStepKurus).round() * _extraStepKurus)
                              .clamp(0, sliderMax);
                      setState(() => _draggingExtraKurus = snapped);
                    },
                    onChangeEnd: (raw) {
                      final snapped =
                          ((raw / _extraStepKurus).round() * _extraStepKurus)
                              .clamp(0, sliderMax);
                      setState(() => _draggingExtraKurus = null);
                      unawaited(setDebtExtra(ref, snapped));
                    },
                  ),
                ),
                Text(
                  'Aylık toplam borç ödemesi ${MoneyUtils.formatKurus(monthlyTotalKurus, compactDecimalsIfZero: true)}',
                  style: TextStyle(
                    fontSize: 13,
                    color: tokens.muted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (savingsKurus > 0) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Çığ, Kartopu\'ya göre ${MoneyUtils.formatKurus(savingsKurus, compactDecimalsIfZero: true)} daha az faiz',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: tokens.income,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 28),
          SectionHeader(
            'Kapatma sırası',
            trailing: Pressable(
              key: const Key('addDebtButton'),
              semanticLabel: 'Borç ekle',
              onTap: () => showAddDebtSheet(context),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Text(
                  'Borç ekle',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: tokens.accent,
                  ),
                ),
              ),
            ),
          ),
          if (orderedDebts.isEmpty)
            SurfaceBox(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
              child: Text(
                'Henüz borç kaydı yok.',
                style: TextStyle(fontSize: 14, color: tokens.muted),
              ),
            )
          else
            SurfaceBox(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < orderedDebts.length; i++)
                    _PayoffOrderRow(
                      debt: orderedDebts[i],
                      kindLabel: _kindLabel(orderedDebts[i].kind),
                      payoffLabel: milestoneById[orderedDebts[i].id] != null
                          ? _shortMonthYear(
                              DateTime(
                                today.year,
                                today.month +
                                    milestoneById[orderedDebts[i].id]!
                                        .paidOffMonth,
                              ),
                            )
                          : '30+ yıl',
                      divider: i < orderedDebts.length - 1,
                      onTap: orderedDebts[i].kind == DebtKind.card
                          ? () {
                              if (isWide) {
                                setState(
                                  () => _selectedCardId = orderedDebts[i].id,
                                );
                              } else {
                                context.push(
                                  '/debt/card/${orderedDebts[i].id}',
                                );
                              }
                            }
                          : null,
                    ),
                ],
              ),
            ),
        ],
      );

      if (!isWide) {
        return mainColumn;
      }

      final selectedCardId = _resolveSelectedCardId(cards);
      return LayoutBuilder(
        builder: (context, constraints) {
          final leftWidth = math.min(520.0, (constraints.maxWidth - 24) / 2);
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: leftWidth, child: mainColumn),
              const SizedBox(width: 24),
              Expanded(
                child: selectedCardId != null
                    ? CardDetailBody(
                        key: ValueKey<String>(selectedCardId),
                        accountId: selectedCardId,
                        showEditAction: true,
                      )
                    : SurfaceBox(
                        padding: const EdgeInsets.all(20),
                        child: Text(
                          'Kart eklediğinizde detayları burada görünür.',
                          style: TextStyle(fontSize: 14, color: tokens.muted),
                        ),
                      ),
              ),
            ],
          );
        },
      );
    }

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
                        header,
                        const SizedBox(height: 24),
                        buildBody(),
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
                    header,
                    const SizedBox(height: 20),
                    buildBody(),
                  ],
                ),
              ),
      ),
    );
  }
}

class _DebtHeader extends StatelessWidget {
  const _DebtHeader({required this.policyRateText, required this.onSettings});

  final String? policyRateText;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Borç',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w600,
                  color: tokens.text,
                  height: 1.15,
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
        ),
        if (policyRateText != null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: tokens.raised,
              borderRadius: BorderRadius.circular(BerrakRadius.chip),
            ),
            child: Text(
              'Politika faizi $policyRateText',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: tokens.muted,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _TotalDebtSummary extends StatelessWidget {
  const _TotalDebtSummary({
    required this.totalDebtKurus,
    required this.debtFreeText,
  });

  final int totalDebtKurus;
  final String debtFreeText;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Toplam borç',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: tokens.muted,
          ),
        ),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: MoneyText(
            totalDebtKurus,
            size: 40,
            weight: FontWeight.w600,
            color: tokens.text,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          debtFreeText,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: tokens.muted,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _StrategySegmentedControl extends StatelessWidget {
  const _StrategySegmentedControl({
    required this.selected,
    required this.onSelect,
  });

  final DebtPayoffStrategy selected;
  final ValueChanged<DebtPayoffStrategy> onSelect;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: tokens.raised,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: _SegmentButton(
              label: 'Çığ',
              selected: selected == DebtPayoffStrategy.avalanche,
              onTap: () => onSelect(DebtPayoffStrategy.avalanche),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _SegmentButton(
              label: 'Kartopu',
              selected: selected == DebtPayoffStrategy.snowball,
              onTap: () => onSelect(DebtPayoffStrategy.snowball),
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      child: Container(
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? tokens.surf : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          border: selected ? Border.all(color: tokens.line) : null,
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 14,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? tokens.text : tokens.muted,
          ),
        ),
      ),
    );
  }
}

class _PayoffOrderRow extends StatelessWidget {
  const _PayoffOrderRow({
    required this.debt,
    required this.kindLabel,
    required this.payoffLabel,
    required this.divider,
    this.onTap,
  });

  final PlanDebt debt;
  final String kindLabel;
  final String payoffLabel;
  final bool divider;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    return RowTile(
      title: debt.name,
      subtitle: '$kindLabel · $payoffLabel',
      amount: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 132),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: MoneyText(
            debt.item.balanceKurus,
            size: 15,
            weight: FontWeight.w600,
          ),
        ),
      ),
      trailing: onTap != null
          ? PhIcon(Ph.caretRight, size: 16, color: tokens.muted)
          : null,
      divider: divider,
      onTap: onTap,
    );
  }
}
