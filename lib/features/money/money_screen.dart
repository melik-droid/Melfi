import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/database/app_database.dart';
import '../../core/database/database_provider.dart';
import '../../design/design.dart';
import '../home/home_providers.dart';
import 'money_providers.dart';
import 'subscription_detail.dart';
import 'widgets/flow_bar.dart';
import 'widgets/living_section.dart';
import 'widgets/recurring_form.dart';
import 'widgets/recurring_section.dart';

/// Berrak Para ekranı.
class MoneyScreen extends ConsumerWidget {
  const MoneyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.berrak;
    final isWide = MediaQuery.sizeOf(context).width >= BerrakBreakpoints.wide;
    final flowAsync = ref.watch(selectedMonthFlowProvider);
    final reviewCount = ref.watch(reviewCountProvider).value ?? 0;

    final streamRules = ref.watch(recurringRulesStreamProvider).value;
    final inputRules = ref.watch(cashFlowInputsProvider).value?.rules;
    final allRules = (streamRules != null && streamRules.isNotEmpty)
        ? streamRules
        : (inputRules ?? const <RecurringRule>[]);
    final activeRules = [
      for (final r in allRules)
        if (r.isActive && r.deletedAt == null) r,
    ];

    final incomeRules = [
      for (final r in activeRules)
        if (r.kind == 'income') r,
    ];
    final billRules = [
      for (final r in activeRules)
        if (r.kind == 'bill') r,
    ];
    final subRules = [
      for (final r in activeRules)
        if (r.kind == 'subscription') r,
    ];

    final installmentSummaries =
        ref.watch(activeInstallmentSummariesProvider).value ??
        const <ActiveInstallmentSummary>[];
    final activeLoans =
        ref.watch(activeLoansStreamProvider).value ?? const <Loan>[];
    final hasInstallmentsOrLoans =
        installmentSummaries.isNotEmpty || activeLoans.isNotEmpty;

    final bottomPadding = MediaQuery.paddingOf(context).bottom + 96;

    final header = _ParaHeader(
      reviewCount: reviewCount,
      onSettings: () => context.push('/settings'),
      onMoves: () => context.push('/money/moves'),
      onCalendar: () => context.push('/money/calendar'),
    );

    void openSubDetail(RecurringRule rule) {
      if (isWide) {
        showSubscriptionDetailDialog(context, ruleId: rule.id);
      } else {
        context.push('/money/sub/${rule.id}');
      }
    }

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
        final flowBar = FlowBar(key: const Key('flowBar'), flow: flow);
        final incomeSection = RecurringSection(
          key: const Key('incomeSection'),
          title: 'Gelir',
          kind: 'income',
          rules: incomeRules,
          emptyText: 'Henüz gelir yok.',
          emptyActionLabel: 'Gelir ekle',
          onAdd: () => showRecurringForm(context, kind: 'income'),
          onTapRule: (r) => showRecurringForm(context, kind: 'income', edit: r),
        );
        final billsSection = RecurringSection(
          key: const Key('billsSection'),
          title: 'Faturalar',
          kind: 'bill',
          rules: billRules,
          emptyText: 'Henüz fatura yok.',
          onAdd: () => showRecurringForm(context, kind: 'bill'),
          onTapRule: (r) => showRecurringForm(context, kind: 'bill', edit: r),
        );
        final subsSection = RecurringSection(
          key: const Key('subsSection'),
          title: 'Abonelikler',
          kind: 'subscription',
          rules: subRules,
          emptyText: 'Henüz abonelik yok.',
          onAdd: () => showRecurringForm(context, kind: 'subscription'),
          onTapRule: openSubDetail,
        );
        final installmentsSection = hasInstallmentsOrLoans
            ? _InstallmentsAndLoansSection(
                key: const Key('installmentsSection'),
                installments: installmentSummaries,
                loans: activeLoans,
                onTap: () => context.go('/debt'),
              )
            : null;
        const livingSection = LivingSection(key: Key('livingSection'));

        if (isWide) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    flowBar,
                    const SizedBox(height: 24),
                    incomeSection,
                    const SizedBox(height: 24),
                    billsSection,
                    const SizedBox(height: 24),
                    subsSection,
                  ],
                ),
              ),
              const SizedBox(width: 24),
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (installmentsSection != null) ...[
                      installmentsSection,
                      const SizedBox(height: 24),
                    ],
                    livingSection,
                  ],
                ),
              ),
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            flowBar,
            const SizedBox(height: 24),
            incomeSection,
            const SizedBox(height: 24),
            billsSection,
            const SizedBox(height: 24),
            subsSection,
            if (installmentsSection != null) ...[
              const SizedBox(height: 24),
              installmentsSection,
            ],
            const SizedBox(height: 24),
            livingSection,
          ],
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
                        header,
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
                    header,
                    const SizedBox(height: 20),
                    bodyContent,
                  ],
                ),
              ),
      ),
    );
  }
}

class _ParaHeader extends StatelessWidget {
  const _ParaHeader({
    required this.reviewCount,
    required this.onSettings,
    required this.onMoves,
    required this.onCalendar,
  });

  final int reviewCount;
  final VoidCallback onSettings;
  final VoidCallback onMoves;
  final VoidCallback onCalendar;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Para',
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
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _OutlinedActionButton(
                key: const Key('movesButton'),
                icon: Ph.listBullets,
                label: 'Hareketler',
                badgeCount: reviewCount > 0 ? reviewCount : null,
                onTap: onMoves,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _OutlinedActionButton(
                key: const Key('calendarButton'),
                icon: Ph.calendarBlank,
                label: 'Takvim',
                onTap: onCalendar,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _OutlinedActionButton extends StatelessWidget {
  const _OutlinedActionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.badgeCount,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final int? badgeCount;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: tokens.surf,
          borderRadius: BorderRadius.circular(BerrakRadius.button),
          border: Border.all(color: tokens.line),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            PhIcon(icon, size: 18, color: tokens.text),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: tokens.text,
                ),
              ),
            ),
            if (badgeCount != null) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: tokens.accentSoft,
                  borderRadius: BorderRadius.circular(BerrakRadius.chip),
                ),
                child: Text(
                  '$badgeCount',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: tokens.accent,
                    fontFeatures: const [FontFeature.tabularFigures()],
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

class _InstallmentsAndLoansSection extends StatelessWidget {
  const _InstallmentsAndLoansSection({
    super.key,
    required this.installments,
    required this.loans,
    required this.onTap,
  });

  final List<ActiveInstallmentSummary> installments;
  final List<Loan> loans;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    final totalRows = installments.length + loans.length;
    var index = 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader('Taksitler ve krediler'),
        SurfaceBox(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final plan in installments)
                RowTile(
                  title: plan.title,
                  subtitle: '${plan.remainingCount} taksit kaldı',
                  amount: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 140),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: MoneyText(
                        plan.monthlyKurus,
                        size: 15,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                  trailing: PhIcon(
                    Ph.caretRight,
                    size: 16,
                    color: tokens.muted,
                  ),
                  divider: (++index) < totalRows,
                  onTap: onTap,
                ),
              for (final loan in loans)
                RowTile(
                  title: loan.name,
                  subtitle:
                      '${(loan.termMonths - loan.paidInstallments).clamp(0, loan.termMonths)} taksit kaldı',
                  amount: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 140),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: MoneyText(
                        loan.monthlyInstallmentKurus,
                        size: 15,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                  trailing: PhIcon(
                    Ph.caretRight,
                    size: 16,
                    color: tokens.muted,
                  ),
                  divider: (++index) < totalRows,
                  onTap: onTap,
                ),
            ],
          ),
        ),
      ],
    );
  }
}
