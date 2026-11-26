import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../design/tokens.dart';
import '../../core/constants/tr_finance_defaults.dart';
import '../../core/database/app_database.dart';
import '../../core/database/database_provider.dart';
import '../../core/financial_engine/credit_card_engine.dart';
import '../../core/utils/money.dart';
import '../transactions/add_transaction_sheet.dart';

class CreditCardsScreen extends ConsumerWidget {
  const CreditCardsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cards = ref.watch(creditCardsStreamProvider).value ?? const [];
    final installments =
        ref.watch(upcomingInstallmentsStreamProvider).value ?? const [];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kredi Kartları & Faiz Simülatörü',
            style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddCardDialog(context, ref),
        icon: const Icon(Icons.add_card),
        label: const Text('Kart Ekle'),
      ),
      body: cards.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.credit_card_outlined, size: 56),
                    const SizedBox(height: 12),
                    Text(
                      'Henüz kredi kartı eklemedin',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'İş Bankası Maximum veya Ziraat Bankkart gibi kartlarını ekle; hesap kesim, taksitler ve asgari ödeme faiz+KKDF+BSMV maliyetini canlı gör.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              itemCount: cards.length,
              separatorBuilder: (_, _) => const SizedBox(height: 14),
              itemBuilder: (context, index) {
                final (acc, profile) = cards[index];
                final cardInstallments = installments
                    .where((i) => i.accountId == acc.id)
                    .toList();
                return _CreditCardItem(
                  account: acc,
                  profile: profile,
                  upcomingInstallments: cardInstallments,
                );
              },
            ),
    );
  }

  Future<void> _showAddCardDialog(BuildContext context, WidgetRef ref) async {
    final nameCtrl = TextEditingController(text: 'İş Bankası Maximum');
    final bankCtrl = TextEditingController(text: 'İş Bankası');
    final limitCtrl = TextEditingController(text: '100.000');
    final debtCtrl = TextEditingController(text: '0');
    final closingCtrl = TextEditingController(text: '15');
    final dueCtrl = TextEditingController(text: '25');
    final contractualCtrl = TextEditingController(text: '4.50');
    final overdueCtrl = TextEditingController(text: '4.80');

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yeni Kredi Kartı'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 8,
                children: [
                  ActionChip(
                    label: const Text('İş Bankası Maximum'),
                    onPressed: () {
                      nameCtrl.text = 'İş Bankası Maximum';
                      bankCtrl.text = 'İş Bankası';
                    },
                  ),
                  ActionChip(
                    label: const Text('Ziraat Bankkart'),
                    onPressed: () {
                      nameCtrl.text = 'Ziraat Bankkart';
                      bankCtrl.text = 'Ziraat Bankası';
                    },
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Kart Adı'),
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
                  labelText: 'Kart Limiti (TL)',
                  prefixText: '₺ ',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: debtCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Güncel Toplam Borç (TL)',
                  prefixText: '₺ ',
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: closingCtrl,
                      keyboardType: TextInputType.number,
                      decoration:
                          const InputDecoration(labelText: 'Kesim Günü'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: dueCtrl,
                      keyboardType: TextInputType.number,
                      decoration:
                          const InputDecoration(labelText: 'Son Ödeme Günü'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: contractualCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration:
                          const InputDecoration(labelText: 'Akdi Faiz (%)'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: overdueCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration:
                          const InputDecoration(labelText: 'Gecikme (%)'),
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
              final limit = MoneyUtils.parseToKurus(limitCtrl.text) ?? 0;
              final debt = MoneyUtils.parseToKurus(debtCtrl.text) ?? 0;
              final closing = (int.tryParse(closingCtrl.text) ?? 15).clamp(1, 31);
              final due = (int.tryParse(dueCtrl.text) ?? 25).clamp(1, 31);
              final cRate = (double.tryParse(
                        contractualCtrl.text.replaceAll(',', '.'),
                      ) ??
                      4.5) /
                  100.0;
              final oRate = (double.tryParse(
                        overdueCtrl.text.replaceAll(',', '.'),
                      ) ??
                      4.8) /
                  100.0;

              if (nameCtrl.text.trim().isNotEmpty && limit > 0) {
                final minRate =
                    CreditCardEngine.defaultMinPaymentRateForLimit(limit);
                final isZiraat =
                    bankCtrl.text.toLowerCase().contains('ziraat');
                await ref.read(databaseProvider).createCreditCard(
                      name: nameCtrl.text.trim(),
                      bankName: bankCtrl.text.trim(),
                      creditLimitKurus: limit,
                      currentDebtKurus: debt,
                      closingDay: closing,
                      dueDay: due,
                      minPaymentRate: minRate,
                      contractualMonthlyRate: cRate,
                      overdueMonthlyRate: oRate,
                      kkdfRate: TrFinanceDefaults.kkdfRate,
                      bsmvRate: TrFinanceDefaults.bsmvRate,
                      colorHex: isZiraat ? 0xFFB91C1C : 0xFF1D4ED8,
                    );
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Ekle'),
          ),
        ],
      ),
    );
  }
}

class _CreditCardItem extends StatefulWidget {
  const _CreditCardItem({
    required this.account,
    required this.profile,
    required this.upcomingInstallments,
  });

  final Account account;
  final CreditCardProfile profile;
  final List<InstallmentItem> upcomingInstallments;

  @override
  State<_CreditCardItem> createState() => _CreditCardItemState();
}

class _CreditCardItemState extends State<_CreditCardItem> {
  double _paymentRatio = 0.40;
  bool _showSimulator = false;

  @override
  void initState() {
    super.initState();
    _paymentRatio = widget.profile.minPaymentRate;
  }

  @override
  Widget build(BuildContext context) {
    final debt = widget.account.balanceKurus < 0
        ? widget.account.balanceKurus.abs()
        : 0;
    final limit = widget.profile.creditLimitKurus;
    final usageRatio = limit > 0 ? (debt / limit).clamp(0.0, 1.0) : 0.0;
    final available = (limit - debt).clamp(0, limit);

    final period = CreditCardEngine.statementPeriodForDate(
      referenceDate: DateTime.now(),
      closingDay: widget.profile.closingDay,
      dueDay: widget.profile.dueDay,
    );
    final dateFmt = DateFormat('d MMM yyyy', 'tr_TR');

    final simulatedPayment = (debt * _paymentRatio).round();
    final sim = CreditCardEngine.simulatePayment(
      statementBalanceKurus: debt,
      paymentAmountKurus: simulatedPayment,
      minPaymentRate: widget.profile.minPaymentRate,
      monthlyContractualRate: widget.profile.contractualMonthlyRate,
      monthlyOverdueRate: widget.profile.overdueMonthlyRate,
      kkdfRate: widget.profile.kkdfRate,
      bsmvRate: widget.profile.bsmvRate,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor:
                      Color(widget.account.colorHex).withValues(alpha: 0.15),
                  child: Icon(
                    Icons.credit_card,
                    color: Color(widget.account.colorHex),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.account.name,
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        'Kesim: ${dateFmt.format(period.closingDate)} · Son Ödeme: ${dateFmt.format(period.dueDate)}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      MoneyUtils.formatKurus(debt),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: debt > 0
                                ? context.berrak.debt
                                : context.berrak.income,
                          ),
                    ),
                    Text(
                      'Limit: ${MoneyUtils.formatKurus(limit, compactDecimalsIfZero: true)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: usageRatio,
              minHeight: 8,
              borderRadius: BorderRadius.circular(8),
              color: usageRatio > 0.8
                  ? context.berrak.debt
                  : Color(widget.account.colorHex),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Kullanılabilir: ${MoneyUtils.formatKurus(available, compactDecimalsIfZero: true)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                Text(
                  'Asgari (${MoneyUtils.formatPercent(widget.profile.minPaymentRate, decimals: 0)}): ${MoneyUtils.formatKurus(sim.minimumPaymentKurus)}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonalIcon(
                  icon: const Icon(Icons.shopping_bag_outlined, size: 18),
                  label: const Text('Harcama / Taksit'),
                  onPressed: () => showAddTransactionSheet(
                    context,
                    initialType: 'expense',
                    preselectedAccountId: widget.account.id,
                  ),
                ),
                FilledButton.tonalIcon(
                  icon: const Icon(Icons.payments_outlined, size: 18),
                  label: const Text('Borç Öde'),
                  onPressed: () => showAddTransactionSheet(
                    context,
                    initialType: 'card_payment',
                  ),
                ),
                OutlinedButton.icon(
                  icon: Icon(
                    _showSimulator
                        ? Icons.expand_less
                        : Icons.calculate_outlined,
                    size: 18,
                  ),
                  label: const Text('Faiz Simülatörü'),
                  onPressed: () =>
                      setState(() => _showSimulator = !_showSimulator),
                ),
              ],
            ),
            if (_showSimulator) ...[
              const Divider(height: 24),
              Text(
                'Canlı Ödeme & Faiz Simülatörü (KKDF %${(widget.profile.kkdfRate * 100).round()} + BSMV %${(widget.profile.bsmvRate * 100).round()} dahil)',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Ödenecek Tutar (${(_paymentRatio * 100).round()}%):'),
                  Text(
                    MoneyUtils.formatKurus(simulatedPayment),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              Slider(
                value: _paymentRatio,
                min: 0,
                max: 1,
                divisions: 20,
                onChanged: (v) => setState(() => _paymentRatio = v),
              ),
              _SimLine('Devreden Anapara', sim.remainingPrincipalKurus),
              _SimLine(
                'Akdi Faiz (${MoneyUtils.formatPercent(widget.profile.contractualMonthlyRate)})',
                sim.contractualInterestKurus,
              ),
              if (sim.overdueInterestKurus > 0)
                _SimLine(
                  'Gecikme Faizi (${MoneyUtils.formatPercent(widget.profile.overdueMonthlyRate)})',
                  sim.overdueInterestKurus,
                  highlight: context.berrak.debt,
                ),
              _SimLine('KKDF + BSMV Vergisi', sim.kkdfKurus + sim.bsmvKurus),
              const Divider(),
              _SimLine(
                'Gelecek Ekstreye Binecek Toplam Faiz + Vergi',
                sim.totalInterestAndTaxKurus,
                bold: true,
                highlight: sim.totalInterestAndTaxKurus > 0
                    ? context.berrak.debt
                    : context.berrak.income,
              ),
              _SimLine(
                'Gelecek Aya Devredecek Toplam Borç',
                sim.nextCycleProjectedRolloverKurus,
                bold: true,
              ),
            ],
            if (widget.upcomingInstallments.isNotEmpty) ...[
              const Divider(height: 24),
              Text(
                'Gelecek Taksitler (${widget.upcomingInstallments.length} adet)',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              for (final item in widget.upcomingInstallments.take(4))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${DateFormat('MMM yyyy', 'tr_TR').format(item.statementMonth)} · ${item.installmentNumber}/${item.totalInstallments}. taksit',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      Text(
                        MoneyUtils.formatKurus(item.amountKurus),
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

class _SimLine extends StatelessWidget {
  const _SimLine(
    this.label,
    this.kurus, {
    this.bold = false,
    this.highlight,
  });

  final String label;
  final int kurus;
  final bool bold;
  final Color? highlight;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontWeight: bold ? FontWeight.w700 : FontWeight.normal,
              ),
            ),
          ),
          Text(
            MoneyUtils.formatKurus(kurus),
            style: TextStyle(
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              color: highlight,
            ),
          ),
        ],
      ),
    );
  }
}
