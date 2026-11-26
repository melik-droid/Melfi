import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../design/design.dart';
import '../../core/database/app_database.dart';
import '../../core/database/database_provider.dart';
import '../../core/financial_engine/credit_card_engine.dart';
import '../../core/utils/money.dart';
import '../transactions/add_transaction_sheet.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final accounts = ref.watch(accountsStreamProvider).value ?? const [];
    final transactions =
        ref.watch(recentTransactionsStreamProvider).value ?? const [];
    final categories = ref.watch(categoriesStreamProvider).value ?? const [];
    final cards = ref.watch(creditCardsStreamProvider).value ?? const [];
    final loans = ref.watch(activeLoansStreamProvider).value ?? const [];
    final personalDebts =
        ref.watch(personalDebtsStreamProvider).value ?? const [];
    final assets = ref.watch(assetHoldingsStreamProvider).value ?? const [];
    final goals = ref.watch(savingsGoalsStreamProvider).value ?? const [];

    final catMap = {for (final c in categories) c.id: c};

    // Bu ayın işlemleri
    final monthTx = transactions.where(
      (t) => t.occurredAt.year == now.year && t.occurredAt.month == now.month,
    );

    var monthIncome = 0;
    var monthExpense = 0;
    final expenseByCategory = <String, int>{};

    for (final t in monthTx) {
      if (t.type == 'income') {
        monthIncome += t.amountKurus;
      } else if (t.type == 'expense' || t.type == 'interest') {
        monthExpense += t.amountKurus;
        final cid = t.categoryId ?? 'cat_exp_other';
        expenseByCategory[cid] = (expenseByCategory[cid] ?? 0) + t.amountKurus;
      }
    }

    // Varlıklar ve Borçlar -> Net Değer
    final liquidBalance = accounts
        .where(
          (a) =>
              a.type == 'checking' || a.type == 'cash' || a.type == 'savings',
        )
        .fold<int>(0, (s, a) => s + a.balanceKurus);
    final assetTotal = assets.fold<int>(
      0,
      (s, a) => s + (a.quantity * a.unitPriceTryKurus).round(),
    );
    final cardDebtTotal = cards.fold<int>(
      0,
      (s, pair) =>
          s + (pair.$1.balanceKurus < 0 ? pair.$1.balanceKurus.abs() : 0),
    );
    final kmhDebtTotal = accounts
        .where((a) => a.type == 'kmh' && a.balanceKurus < 0)
        .fold<int>(0, (s, a) => s + a.balanceKurus.abs());
    final loanDebtTotal = loans.fold<int>(
      0,
      (s, l) => s + l.remainingPrincipalKurus,
    );
    final personalIOweTotal = personalDebts
        .where((d) => !d.isSettled && d.direction == 'i_owe')
        .fold<int>(0, (s, d) => s + (d.totalAmountKurus - d.paidAmountKurus));

    final totalAssets = liquidBalance + assetTotal;
    final totalDebts =
        cardDebtTotal + kmhDebtTotal + loanDebtTotal + personalIOweTotal;
    final netWorth = totalAssets - totalDebts;

    final monthlyLoanObligation = loans.fold<int>(
      0,
      (s, l) => s + l.monthlyInstallmentKurus,
    );
    final freeCashFlow = monthIncome - monthExpense;

    final isWide = MediaQuery.sizeOf(context).width >= 900;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Melfi Finans Özeti',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            Text(
              DateFormat('MMMM yyyy', 'tr_TR').format(now),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Pressable(
              semanticLabel: 'Ayarlar',
              onTap: () => context.push('/settings'),
              child: const Padding(
                padding: EdgeInsets.all(6),
                child: PhIcon(Ph.userCircle, size: 30),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showAddTransactionSheet(context),
        icon: const Icon(Icons.add),
        label: const Text('İşlem Ekle'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {},
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          children: [
            // Üst KPI Kartları
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _KpiCard(
                  title: 'Net Değer',
                  value: MoneyUtils.formatKurus(netWorth),
                  subtitle:
                      'Varlık ${MoneyUtils.formatKurus(totalAssets, compactDecimalsIfZero: true)} · Borç ${MoneyUtils.formatKurus(totalDebts, compactDecimalsIfZero: true)}',
                  icon: Icons.account_balance_wallet,
                  color: netWorth >= 0
                      ? context.berrak.accent
                      : context.berrak.debt,
                  width: isWide ? 280 : double.infinity,
                ),
                _KpiCard(
                  title: 'Bu Ay Gelir',
                  value: MoneyUtils.formatKurus(monthIncome),
                  subtitle: 'Toplam nakit girişi',
                  icon: Icons.arrow_downward_rounded,
                  color: context.berrak.income,
                  width: isWide
                      ? 220
                      : (MediaQuery.sizeOf(context).width - 44) / 2,
                ),
                _KpiCard(
                  title: 'Bu Ay Harcama',
                  value: MoneyUtils.formatKurus(monthExpense),
                  subtitle:
                      'Kredi taksit yükü: ${MoneyUtils.formatKurus(monthlyLoanObligation, compactDecimalsIfZero: true)}',
                  icon: Icons.arrow_upward_rounded,
                  color: context.berrak.debt,
                  width: isWide
                      ? 220
                      : (MediaQuery.sizeOf(context).width - 44) / 2,
                ),
                _KpiCard(
                  title: 'Aylık Nakit Akışı',
                  value: MoneyUtils.formatKurus(freeCashFlow, showSign: true),
                  subtitle: freeCashFlow >= 0
                      ? 'Birikim / ek borç ödeme kapasitesi'
                      : 'Bu ay gelir gideri karşılamıyor',
                  icon: Icons.savings_outlined,
                  color: freeCashFlow >= 0
                      ? context.berrak.saving
                      : context.berrak.subscription,
                  width: isWide ? 260 : double.infinity,
                ),
              ],
            ),
            const SizedBox(height: 16),

            // İkinci Satır: Yaklaşan Kart/Kredi Ödemeleri + Kategori Grafiği
            if (isWide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 5,
                    child: _UpcomingPaymentsCard(cards: cards, loans: loans),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    flex: 4,
                    child: _ExpenseChartCard(
                      expenseByCategory: expenseByCategory,
                      catMap: catMap,
                      totalExpense: monthExpense,
                    ),
                  ),
                ],
              )
            else ...[
              _UpcomingPaymentsCard(cards: cards, loans: loans),
              const SizedBox(height: 16),
              _ExpenseChartCard(
                expenseByCategory: expenseByCategory,
                catMap: catMap,
                totalExpense: monthExpense,
              ),
            ],

            const SizedBox(height: 16),

            // Borç & Birikim Özeti
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Borç & Birikim Dağılımı',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        TextButton(
                          onPressed: () => context.go('/debt'),
                          child: const Text('Strateji Planla'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _SummaryRow(
                      'Kredi Kartları Borcu',
                      cardDebtTotal,
                      context.berrak.debt,
                    ),
                    _SummaryRow(
                      'Banka Kredileri Kalan',
                      loanDebtTotal,
                      Colors.deepOrange,
                    ),
                    _SummaryRow(
                      'KMH / Ek Hesap Kullanımı',
                      kmhDebtTotal,
                      context.berrak.subscription,
                    ),
                    _SummaryRow(
                      'Şahsi Borçlar',
                      personalIOweTotal,
                      Colors.purple,
                    ),
                    const Divider(height: 20),
                    _SummaryRow(
                      'Nakit & Vadesiz Hesaplar',
                      liquidBalance,
                      context.berrak.accent,
                    ),
                    _SummaryRow(
                      'Yatırım / Döviz / Altın / Mevduat',
                      assetTotal,
                      context.berrak.income,
                    ),
                    if (goals.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          '${goals.length} aktif birikim hedefi takip ediliyor.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.width,
  });

  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;
  final double width;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, color: color, size: 18),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.labelLarge,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                value,
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w800, color: color),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: Theme.of(context).textTheme.bodySmall,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _UpcomingPaymentsCard extends StatelessWidget {
  const _UpcomingPaymentsCard({required this.cards, required this.loans});

  final List<(Account, CreditCardProfile)> cards;
  final List<Loan> loans;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final dateFmt = DateFormat('d MMM', 'tr_TR');

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Yaklaşan Kart & Kredi Ödemeleri',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                TextButton(
                  onPressed: () => context.go('/debt/cards'),
                  child: const Text('Kartlar'),
                ),
              ],
            ),
            if (cards.isEmpty && loans.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Text(
                  'Henüz kredi kartı veya kredi tanımlanmadı. Kartlar veya Borçlar sekmesinden ekleyerek son ödeme tarihlerini ve faiz maliyetlerini takip edebilirsin.',
                ),
              )
            else ...[
              for (final (acc, profile) in cards) ...[
                Builder(
                  builder: (context) {
                    final period = CreditCardEngine.statementPeriodForDate(
                      referenceDate: now,
                      closingDay: profile.closingDay,
                      dueDay: profile.dueDay,
                    );
                    final debt = acc.balanceKurus < 0
                        ? acc.balanceKurus.abs()
                        : 0;
                    final daysLeft = period.dueDate.difference(now).inDays;
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: Color(acc.colorHex)
                            .withValues(alpha: 0.15),
                        child: Icon(
                          Icons.credit_card,
                          color: Color(acc.colorHex),
                        ),
                      ),
                      title: Text(acc.name),
                      subtitle: Text(
                        'Kesim: ${dateFmt.format(period.closingDate)} · Son Ödeme: ${dateFmt.format(period.dueDate)} (${daysLeft >= 0 ? "$daysLeft gün" : "geçti"})',
                      ),
                      trailing: Text(
                        MoneyUtils.formatKurus(debt),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    );
                  },
                ),
              ],
              for (final loan in loans)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    child: Icon(Icons.account_balance),
                  ),
                  title: Text(loan.name),
                  subtitle: Text(
                    'Taksit ${loan.paidInstallments}/${loan.termMonths} · Kalan ${MoneyUtils.formatKurus(loan.remainingPrincipalKurus, compactDecimalsIfZero: true)}',
                  ),
                  trailing: Text(
                    MoneyUtils.formatKurus(loan.monthlyInstallmentKurus),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ExpenseChartCard extends StatelessWidget {
  const _ExpenseChartCard({
    required this.expenseByCategory,
    required this.catMap,
    required this.totalExpense,
  });

  final Map<String, int> expenseByCategory;
  final Map<String, Category> catMap;
  final int totalExpense;

  @override
  Widget build(BuildContext context) {
    final sorted = expenseByCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Bu Ay Kategori Harcamaları',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            if (sorted.isEmpty || totalExpense == 0)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(child: Text('Bu ay henüz harcama kaydı yok.')),
              )
            else ...[
              SizedBox(
                height: 170,
                child: PieChart(
                  PieChartData(
                    sectionsSpace: 2,
                    centerSpaceRadius: 36,
                    sections: [
                      for (final entry in sorted.take(6))
                        PieChartSectionData(
                          value: entry.value.toDouble(),
                          color: Color(
                            catMap[entry.key]?.colorHex ?? 0xFF64748B,
                          ),
                          radius: 44,
                          title:
                              '${((entry.value / totalExpense) * 100).round()}%',
                          titleStyle: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              for (final entry in sorted.take(5))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: Color(
                            catMap[entry.key]?.colorHex ?? 0xFF64748B,
                          ),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          catMap[entry.key]?.name ?? 'Diğer',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        MoneyUtils.formatKurus(entry.value),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow(this.label, this.amountKurus, this.color);

  final String label;
  final int amountKurus;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label),
          Text(
            MoneyUtils.formatKurus(amountKurus),
            style: TextStyle(fontWeight: FontWeight.w700, color: color),
          ),
        ],
      ),
    );
  }
}
