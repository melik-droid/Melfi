import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../design/tokens.dart';
import '../../core/database/app_database.dart';
import '../../core/database/database_provider.dart';
import '../../core/financial_engine/debt_strategy_engine.dart';
import '../../core/financial_engine/kmh_engine.dart';
import '../../core/financial_engine/loan_engine.dart';
import '../../core/utils/money.dart';

class DebtsScreen extends ConsumerWidget {
  const DebtsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Borç, Kredi & Faiz Yönetimi',
              style: TextStyle(fontWeight: FontWeight.w700)),
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: 'Krediler'),
              Tab(text: 'KMH / Ek Hesap'),
              Tab(text: 'Şahsi Borçlar'),
              Tab(text: 'Kapatma Stratejisi'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _LoansTab(),
            _KmhTab(),
            _PersonalDebtsTab(),
            _StrategyTab(),
          ],
        ),
      ),
    );
  }
}

// ==================== 1. BANKA KREDİLERİ ====================

class _LoansTab extends ConsumerWidget {
  const _LoansTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loans = ref.watch(activeLoansStreamProvider).value ?? const [];

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_loan',
        onPressed: () => _showAddLoanDialog(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Kredi Ekle'),
      ),
      body: loans.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'İhtiyaç, taşıt veya konut kredilerini ekleyerek anapara/faiz/KKDF/BSMV ödeme planını ve erken kapatma tasarrufunu görebilirsin.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              itemCount: loans.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) => _LoanCard(loan: loans[index]),
            ),
    );
  }

  Future<void> _showAddLoanDialog(BuildContext context, WidgetRef ref) async {
    final nameCtrl = TextEditingController(text: 'İş Bankası İhtiyaç Kredisi');
    final bankCtrl = TextEditingController(text: 'İş Bankası');
    final principalCtrl = TextEditingController(text: '100.000');
    final rateCtrl = TextEditingController(text: '3.99');
    final termCtrl = TextEditingController(text: '12');
    var selectedType = LoanType.consumer;
    var firstDue = DateTime.now().add(const Duration(days: 30));

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Yeni Banka Kredisi'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<LoanType>(
                  initialValue: selectedType,
                  decoration: const InputDecoration(labelText: 'Kredi Türü'),
                  items: [
                    for (final lt in LoanType.values)
                      DropdownMenuItem(value: lt, child: Text(lt.label)),
                  ],
                  onChanged: (v) =>
                      setLocal(() => selectedType = v ?? LoanType.consumer),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Kredi Adı'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: bankCtrl,
                  decoration: const InputDecoration(labelText: 'Banka'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: principalCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Kredi Anapara Tutarı (TL)',
                    prefixText: '₺ ',
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: rateCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration:
                            const InputDecoration(labelText: 'Aylık Faiz (%)'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: termCtrl,
                        keyboardType: TextInputType.number,
                        decoration:
                            const InputDecoration(labelText: 'Vade (Ay)'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('İptal'),
            ),
            FilledButton(
              onPressed: () async {
                final principal =
                    MoneyUtils.parseToKurus(principalCtrl.text) ?? 0;
                final rate =
                    (double.tryParse(rateCtrl.text.replaceAll(',', '.')) ??
                            3.99) /
                        100.0;
                final term = (int.tryParse(termCtrl.text) ?? 12).clamp(1, 360);

                if (principal > 0 && nameCtrl.text.trim().isNotEmpty) {
                  final schedule = LoanEngine.generateSchedule(
                    principalKurus: principal,
                    monthlyInterestRate: rate,
                    termMonths: term,
                    firstDueDate: firstDue,
                    kkdfRate: selectedType.defaultKkdfRate,
                    bsmvRate: selectedType.defaultBsmvRate,
                  );

                  await ref.read(databaseProvider).createLoan(
                        name: nameCtrl.text.trim(),
                        bankName: bankCtrl.text.trim(),
                        loanType: selectedType.name,
                        principalKurus: principal,
                        monthlyInterestRate: rate,
                        kkdfRate: selectedType.defaultKkdfRate,
                        bsmvRate: selectedType.defaultBsmvRate,
                        termMonths: term,
                        monthlyInstallmentKurus:
                            schedule.monthlyInstallmentKurus,
                        firstDueDate: firstDue,
                      );
                }
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Hesapla ve Ekle'),
            ),
          ],
        ),
      ),
    );
  }
}

class _LoanCard extends ConsumerWidget {
  const _LoanCard({required this.loan});

  final Loan loan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final schedule = LoanEngine.generateSchedule(
      principalKurus: loan.principalKurus,
      monthlyInterestRate: loan.monthlyInterestRate,
      termMonths: loan.termMonths,
      firstDueDate: loan.firstDueDate,
      kkdfRate: loan.kkdfRate,
      bsmvRate: loan.bsmvRate,
    );

    final progress = loan.termMonths > 0
        ? (loan.paidInstallments / loan.termMonths).clamp(0.0, 1.0)
        : 0.0;

    final nextRow = loan.paidInstallments < schedule.rows.length
        ? schedule.rows[loan.paidInstallments]
        : null;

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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        loan.name,
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        'Aylık ${MoneyUtils.formatPercent(loan.monthlyInterestRate)} · Efektif ${MoneyUtils.formatPercent(schedule.effectiveMonthlyRate)}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      MoneyUtils.formatKurus(loan.remainingPrincipalKurus),
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: context.berrak.debt,
                      ),
                    ),
                    Text(
                      'Taksit: ${MoneyUtils.formatKurus(loan.monthlyInstallmentKurus)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              borderRadius: BorderRadius.circular(8),
            ),
            const SizedBox(height: 6),
            Text(
              'Ödenen Taksit: ${loan.paidInstallments}/${loan.termMonths} · Toplam Faiz+Vergi: ${MoneyUtils.formatKurus(schedule.totalInterestKurus + schedule.totalTaxKurus, compactDecimalsIfZero: true)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (nextRow != null)
                  FilledButton.tonalIcon(
                    icon: const Icon(Icons.check_circle_outline, size: 18),
                    label: Text('${nextRow.installmentNumber}. Taksiti Öde'),
                    onPressed: () async {
                      await ref.read(databaseProvider).markLoanInstallmentPaid(
                            loan: loan,
                            principalPartKurus: nextRow.principalKurus,
                          );
                    },
                  ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.table_rows_outlined, size: 18),
                  label: const Text('Ödeme Planı & Erken Ödeme'),
                  onPressed: () => _showScheduleDialog(context, loan, schedule),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showScheduleDialog(
    BuildContext context,
    Loan loan,
    LoanAmortizationResult schedule,
  ) {
    final extraCtrl = TextEditingController(text: '20.000');
    final dateFmt = DateFormat('d MMM yyyy', 'tr_TR');

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final extra = MoneyUtils.parseToKurus(extraCtrl.text) ?? 0;
          final remMonths =
              (loan.termMonths - loan.paidInstallments).clamp(1, loan.termMonths);
          final earlySim = extra > 0
              ? LoanEngine.simulateExtraPrincipalPayment(
                  currentRemainingPrincipalKurus: loan.remainingPrincipalKurus,
                  remainingMonths: remMonths,
                  extraPaymentKurus: extra,
                  monthlyInterestRate: loan.monthlyInterestRate,
                  nextDueDate: DateTime.now().add(const Duration(days: 30)),
                  kkdfRate: loan.kkdfRate,
                  bsmvRate: loan.bsmvRate,
                )
              : null;

          return AlertDialog(
            title: Text('${loan.name} — Ödeme Planı'),
            content: SizedBox(
              width: 480,
              height: 460,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: extraCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Ara Ödeme Simülasyonu (TL)',
                            prefixText: '₺ ',
                          ),
                          onChanged: (_) => setLocal(() {}),
                        ),
                      ),
                    ],
                  ),
                  if (earlySim != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'Tahmini Tasarruf: ${MoneyUtils.formatKurus(earlySim.interestAndTaxSavedKurus)} faiz+vergi ve ${earlySim.monthsSaved} ay erken bitiş!',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: ctx.berrak.income,
                        ),
                      ),
                    ),
                  const Divider(),
                  Expanded(
                    child: ListView.builder(
                      itemCount: schedule.rows.length,
                      itemBuilder: (_, i) {
                        final r = schedule.rows[i];
                        final isPaid = i < loan.paidInstallments;
                        return ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            radius: 13,
                            backgroundColor: isPaid
                                ? ctx.berrak.income
                                : Colors.grey.withValues(alpha: 0.25),
                            child: Text(
                              '${r.installmentNumber}',
                              style: TextStyle(
                                fontSize: 11,
                                color: isPaid ? Colors.white : null,
                              ),
                            ),
                          ),
                          title: Text(
                            '${dateFmt.format(r.dueDate)} · ${MoneyUtils.formatKurus(r.paymentKurus)}',
                          ),
                          subtitle: Text(
                            'Anapara ${MoneyUtils.formatKurus(r.principalKurus)} · Faiz ${MoneyUtils.formatKurus(r.interestKurus)} · Vergi ${MoneyUtils.formatKurus(r.totalTaxKurus)}',
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Kapat'),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ==================== 2. KMH / EK HESAP ====================

class _KmhTab extends ConsumerWidget {
  const _KmhTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kmhList = ref.watch(kmhAccountsStreamProvider).value ?? const [];

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_kmh',
        onPressed: () => _showAddKmhDialog(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('KMH Ekle'),
      ),
      body: kmhList.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Ek Hesap (KMH) tanımlayarak günlük işleyen faiz + KKDF/BSMV maliyetini anlık takip edebilirsin.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              itemCount: kmhList.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final (acc, profile) = kmhList[index];
                return _KmhCard(account: acc, profile: profile);
              },
            ),
    );
  }

  Future<void> _showAddKmhDialog(BuildContext context, WidgetRef ref) async {
    final nameCtrl = TextEditingController(text: 'İş Bankası Ek Hesap');
    final bankCtrl = TextEditingController(text: 'İş Bankası');
    final limitCtrl = TextEditingController(text: '30.000');
    final usedCtrl = TextEditingController(text: '0');
    final rateCtrl = TextEditingController(text: '5.00');

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yeni KMH / Ek Hesap'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Hesap Adı'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: bankCtrl,
                decoration: const InputDecoration(labelText: 'Banka'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: limitCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'KMH Limiti (TL)',
                  prefixText: '₺ ',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: usedCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Şu An Kullanılan Eksi Tutar (TL)',
                  prefixText: '₺ ',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: rateCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration:
                    const InputDecoration(labelText: 'Aylık KMH Faizi (%)'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () async {
              final limit = MoneyUtils.parseToKurus(limitCtrl.text) ?? 0;
              final used = (MoneyUtils.parseToKurus(usedCtrl.text) ?? 0).abs();
              final rate =
                  (double.tryParse(rateCtrl.text.replaceAll(',', '.')) ?? 5.0) /
                      100.0;
              if (nameCtrl.text.trim().isNotEmpty && limit > 0) {
                await ref.read(databaseProvider).createKmhAccount(
                      name: nameCtrl.text.trim(),
                      bankName: bankCtrl.text.trim(),
                      limitKurus: limit,
                      initialBalanceKurus: -used,
                      monthlyInterestRate: rate,
                    );
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
  }
}

class _KmhCard extends ConsumerWidget {
  const _KmhCard({required this.account, required this.profile});

  final Account account;
  final KmhProfile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(databaseProvider);
    final now = DateTime.now();
    final monthStart = DateTime(now.year, now.month, 1);

    return StreamBuilder<List<KmhEntry>>(
      stream: db.watchKmhEntries(account.id),
      builder: (context, snap) {
        final entries = snap.data ?? const [];
        final points = entries
            .map((e) => KmhBalancePoint(
                  date: e.entryDate,
                  balanceKurus: e.balanceAfterKurus,
                ))
            .toList();
        if (points.isEmpty && account.balanceKurus < 0) {
          points.add(
            KmhBalancePoint(date: monthStart, balanceKurus: account.balanceKurus),
          );
        }

        final accrual = KmhEngine.calculatePeriodAccrual(
          periodStart: monthStart,
          periodEnd: now,
          balanceHistory: points,
          monthlyRate: profile.monthlyInterestRate,
          kkdfRate: profile.kkdfRate,
          bsmvRate: profile.bsmvRate,
        );

        final used = account.balanceKurus < 0 ? account.balanceKurus.abs() : 0;

        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      account.name,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      MoneyUtils.formatKurus(account.balanceKurus),
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: used > 0
                            ? context.berrak.debt
                            : context.berrak.income,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Limit: ${MoneyUtils.formatKurus(profile.limitKurus, compactDecimalsIfZero: true)} · Aylık ${MoneyUtils.formatPercent(profile.monthlyInterestRate)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const Divider(height: 20),
                Text(
                  'Bu Ay İşleyen Faiz + KKDF + BSMV (${accrual.daysInOverdraft} gün eksi): ${MoneyUtils.formatKurus(accrual.totalCostKurus)}',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: context.berrak.subscription,
                  ),
                ),
                Text(
                  'Bugünkü günlük maliyet: ${MoneyUtils.formatKurus(accrual.currentDailyCostKurus)} / gün',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    FilledButton.tonal(
                      onPressed: () => _showMoveDialog(context, db, isWithdraw: true),
                      child: const Text('KMH Kullan (-)'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonal(
                      onPressed: () =>
                          _showMoveDialog(context, db, isWithdraw: false),
                      child: const Text('Borç Yatır (+)'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showMoveDialog(
    BuildContext context,
    AppDatabase db, {
    required bool isWithdraw,
  }) async {
    final ctrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isWithdraw ? 'KMH Kullanım (-)' : 'KMH Borç Ödeme (+)'),
        content: TextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Tutar (TL)',
            prefixText: '₺ ',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () async {
              final kurus = (MoneyUtils.parseToKurus(ctrl.text) ?? 0).abs();
              if (kurus > 0) {
                await db.recordKmhMovement(
                  accountId: account.id,
                  deltaKurus: isWithdraw ? -kurus : kurus,
                  entryDate: DateTime.now(),
                  note: isWithdraw ? 'KMH Çekim' : 'KMH Yatırma',
                );
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
  }
}

// ==================== 3. ŞAHSİ BORÇLAR ====================

class _PersonalDebtsTab extends ConsumerWidget {
  const _PersonalDebtsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final debts = ref.watch(personalDebtsStreamProvider).value ?? const [];

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_personal',
        onPressed: () => _showAddDebtDialog(context, ref),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Şahsi Kayıt'),
      ),
      body: debts.isEmpty
          ? const Center(
              child: Text('Henüz şahsi borç veya alacak kaydı yok.'),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              itemCount: debts.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final d = debts[index];
                final remaining = d.totalAmountKurus - d.paidAmountKurus;
                final isIOwe = d.direction == 'i_owe';

                return Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: (isIOwe
                              ? context.berrak.debt
                              : context.berrak.income)
                          .withValues(alpha: 0.14),
                      child: Icon(
                        isIOwe ? Icons.call_made : Icons.call_received,
                        color: isIOwe
                            ? context.berrak.debt
                            : context.berrak.income,
                      ),
                    ),
                    title: Text(
                      '${d.personName} (${isIOwe ? "Borcum" : "Alacağım"})',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        decoration:
                            d.isSettled ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    subtitle: Text(
                      'Kalan: ${MoneyUtils.formatKurus(remaining)} / Toplam: ${MoneyUtils.formatKurus(d.totalAmountKurus)}',
                    ),
                    trailing: d.isSettled
                        ? const Chip(label: Text('Kapandı'))
                        : FilledButton.tonal(
                            onPressed: () => _showPayDialog(context, ref, d),
                            child: const Text('Ödeme Gir'),
                          ),
                  ),
                );
              },
            ),
    );
  }

  Future<void> _showAddDebtDialog(BuildContext context, WidgetRef ref) async {
    final nameCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    var direction = 'i_owe';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Şahsi Borç / Alacak'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'i_owe', label: Text('Borcum')),
                  ButtonSegment(value: 'owed_to_me', label: Text('Alacağım')),
                ],
                selected: {direction},
                onSelectionChanged: (s) => setLocal(() => direction = s.first),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Kişi Adı'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: amountCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Tutar (TL)',
                  prefixText: '₺ ',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('İptal'),
            ),
            FilledButton(
              onPressed: () async {
                final kurus = MoneyUtils.parseToKurus(amountCtrl.text) ?? 0;
                if (nameCtrl.text.trim().isNotEmpty && kurus > 0) {
                  await ref.read(databaseProvider).createPersonalDebt(
                        personName: nameCtrl.text.trim(),
                        direction: direction,
                        totalAmountKurus: kurus,
                      );
                }
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Ekle'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showPayDialog(
    BuildContext context,
    WidgetRef ref,
    PersonalDebt debt,
  ) async {
    final rem = debt.totalAmountKurus - debt.paidAmountKurus;
    final ctrl = TextEditingController(text: (rem / 100).toStringAsFixed(2));
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${debt.personName} — Ödeme'),
        content: TextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Ödenen Tutar (TL)',
            prefixText: '₺ ',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () async {
              final kurus = MoneyUtils.parseToKurus(ctrl.text) ?? 0;
              if (kurus > 0) {
                await ref.read(databaseProvider).addPersonalDebtPayment(
                      debt: debt,
                      amountKurus: kurus,
                    );
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
  }
}

// ==================== 4. BORÇ KAPATMA STRATEJİSİ ====================

class _StrategyTab extends ConsumerStatefulWidget {
  const _StrategyTab();

  @override
  ConsumerState<_StrategyTab> createState() => _StrategyTabState();
}

class _StrategyTabState extends ConsumerState<_StrategyTab> {
  double _extraBudgetTl = 5000;

  @override
  Widget build(BuildContext context) {
    final cards = ref.watch(creditCardsStreamProvider).value ?? const [];
    final loans = ref.watch(activeLoansStreamProvider).value ?? const [];
    final kmhs = ref.watch(kmhAccountsStreamProvider).value ?? const [];
    final personalDebts =
        ref.watch(personalDebtsStreamProvider).value ?? const [];

    final debtItems = <StrategyDebtItem>[
      for (final (acc, profile) in cards)
        if (acc.balanceKurus < 0)
          StrategyDebtItem(
            id: acc.id,
            name: acc.name,
            balanceKurus: acc.balanceKurus.abs(),
            effectiveMonthlyRate: profile.contractualMonthlyRate *
                (1 + profile.kkdfRate + profile.bsmvRate),
            minimumPaymentKurus:
                (acc.balanceKurus.abs() * profile.minPaymentRate).round(),
          ),
      for (final (acc, profile) in kmhs)
        if (acc.balanceKurus < 0)
          StrategyDebtItem(
            id: acc.id,
            name: acc.name,
            balanceKurus: acc.balanceKurus.abs(),
            effectiveMonthlyRate: profile.monthlyInterestRate *
                (1 + profile.kkdfRate + profile.bsmvRate),
            minimumPaymentKurus: (acc.balanceKurus.abs() * 0.15).round(),
          ),
      for (final loan in loans)
        if (loan.remainingPrincipalKurus > 0)
          StrategyDebtItem(
            id: loan.id,
            name: loan.name,
            balanceKurus: loan.remainingPrincipalKurus,
            effectiveMonthlyRate:
                loan.monthlyInterestRate * (1 + loan.kkdfRate + loan.bsmvRate),
            minimumPaymentKurus: loan.monthlyInstallmentKurus,
          ),
      for (final d in personalDebts)
        if (!d.isSettled && d.direction == 'i_owe')
          StrategyDebtItem(
            id: d.id,
            name: 'Şahsi: ${d.personName}',
            balanceKurus: d.totalAmountKurus - d.paidAmountKurus,
            effectiveMonthlyRate: 0.0,
            minimumPaymentKurus:
                ((d.totalAmountKurus - d.paidAmountKurus) * 0.10)
                    .round()
                    .clamp(10000, d.totalAmountKurus - d.paidAmountKurus),
          ),
    ];

    if (debtItems.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Harika! Aktif faizli veya şahsi borcun görünmüyor. Kredi kartı, kredi veya KMH eklediğinde Çığ vs Kartopu borç kapatma planı burada otomatik oluşur.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final comparison = DebtStrategyEngine.compareStrategies(
      debts: debtItems,
      monthlyExtraBudgetKurus: (_extraBudgetTl * 100).round(),
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Aylık Ekstra Borç Kapatma Bütçesi: ${MoneyUtils.formatKurus((_extraBudgetTl * 100).round(), compactDecimalsIfZero: true)}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Slider(
                  value: _extraBudgetTl,
                  min: 0,
                  max: 50000,
                  divisions: 50,
                  onChanged: (v) => setState(() => _extraBudgetTl = v),
                ),
                Text(
                  comparison.avalancheInterestSavingsKurus > 0
                      ? 'Çığ (Avalanche) yöntemi bu senaryoda ${MoneyUtils.formatKurus(comparison.avalancheInterestSavingsKurus)} daha az faiz ödemeni sağlar!'
                      : 'İki yöntem bu bütçe ile benzer faiz maliyeti üretiyor.',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: context.berrak.income,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        _StrategyResultCard(result: comparison.avalanche, isRecommended: true),
        const SizedBox(height: 12),
        _StrategyResultCard(result: comparison.snowball, isRecommended: false),
      ],
    );
  }
}

class _StrategyResultCard extends StatelessWidget {
  const _StrategyResultCard({
    required this.result,
    required this.isRecommended,
  });

  final DebtStrategyResult result;
  final bool isRecommended;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    result.strategy.title,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                if (isRecommended)
                  const Chip(
                    label: Text('En Az Faiz'),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            Text(
              result.strategy.description,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            Text(
              'Borçsuz Olma Süresi: ${result.reachedCap ? "360+ ay (bütçeyi artır)" : "${result.totalMonths} ay"}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            Text(
              'Toplam Ödenecek Faiz+Vergi: ${MoneyUtils.formatKurus(result.totalInterestPaidKurus)}',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: context.berrak.debt,
              ),
            ),
            const Divider(height: 20),
            for (final m in result.milestones)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('${m.paidOffMonth}. ayda kapanır · ${m.debtName}'),
                    Text(
                      'Faiz: ${MoneyUtils.formatKurus(m.totalInterestPaidKurus, compactDecimalsIfZero: true)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
