import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design/tokens.dart';
import '../../core/constants/tr_finance_defaults.dart';
import '../../core/database/app_database.dart';
import '../../core/database/database_provider.dart';
import '../../core/utils/money.dart';

class SavingsScreen extends ConsumerWidget {
  const SavingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goals = ref.watch(savingsGoalsStreamProvider).value ?? const [];
    final assets = ref.watch(assetHoldingsStreamProvider).value ?? const [];

    final totalAssetsTry = assets.fold<int>(
      0,
      (s, a) => s + (a.quantity * a.unitPriceTryKurus).round(),
    );

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Birikim & Varlıklarım',
              style: TextStyle(fontWeight: FontWeight.w700)),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Hedef Kumbaraları'),
              Tab(text: 'Mevduat / Döviz / Altın'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            // 1. HEDEFLER
            Scaffold(
              floatingActionButton: FloatingActionButton.extended(
                heroTag: 'fab_goal',
                onPressed: () => _showAddGoalDialog(context, ref),
                icon: const Icon(Icons.add),
                label: const Text('Hedef Ekle'),
              ),
              body: goals.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'Acil durum fonu, tatil veya yeni ekipman gibi birikim hedefleri ekleyip aylık ilerlemeni takip et.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                      itemCount: goals.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final g = goals[index];
                        final ratio = g.targetAmountKurus > 0
                            ? (g.currentAmountKurus / g.targetAmountKurus)
                                .clamp(0.0, 1.0)
                            : 0.0;
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      g.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 16,
                                      ),
                                    ),
                                    FilledButton.tonal(
                                      onPressed: () =>
                                          _showContributeDialog(context, ref, g),
                                      child: const Text('+ Birikim Ekle'),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                LinearProgressIndicator(
                                  value: ratio,
                                  minHeight: 10,
                                  borderRadius: BorderRadius.circular(8),
                                  color: context.berrak.income,
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Biriken: ${MoneyUtils.formatKurus(g.currentAmountKurus)}',
                                    ),
                                    Text(
                                      'Hedef: ${MoneyUtils.formatKurus(g.targetAmountKurus)} (${(ratio * 100).round()}%)',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w600),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),

            // 2. VARLIKLAR (MEVDUAT / DÖVİZ / ALTIN)
            Scaffold(
              floatingActionButton: FloatingActionButton.extended(
                heroTag: 'fab_asset',
                onPressed: () => _showAddAssetDialog(context, ref),
                icon: const Icon(Icons.add),
                label: const Text('Varlık Ekle'),
              ),
              body: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Toplam Yatırım / Birikim Varlığı'),
                          const SizedBox(height: 6),
                          Text(
                            MoneyUtils.formatKurus(totalAssetsTry),
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: context.berrak.income,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (assets.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(
                        child: Text(
                          'TL Vadeli Mevduat, USD/EUR döviz veya Gram Altın varlıklarını ekleyerek net değerini takip et.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  else
                    for (final a in assets)
                      _AssetCard(asset: a),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showAddGoalDialog(BuildContext context, WidgetRef ref) async {
    final nameCtrl = TextEditingController(text: 'Acil Durum Fonu');
    final targetCtrl = TextEditingController(text: '100.000');
    final currentCtrl = TextEditingController(text: '0');

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yeni Birikim Hedefi'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Hedef Adı'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: targetCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Hedef Tutar (TL)',
                prefixText: '₺ ',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: currentCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Mevcut Birikim (TL)',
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
              final target = MoneyUtils.parseToKurus(targetCtrl.text) ?? 0;
              final current = MoneyUtils.parseToKurus(currentCtrl.text) ?? 0;
              if (nameCtrl.text.trim().isNotEmpty && target > 0) {
                await ref.read(databaseProvider).createSavingsGoal(
                      name: nameCtrl.text.trim(),
                      targetAmountKurus: target,
                      currentAmountKurus: current,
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

  Future<void> _showContributeDialog(
    BuildContext context,
    WidgetRef ref,
    SavingsGoal goal,
  ) async {
    final ctrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${goal.name} — Katkı Ekle'),
        content: TextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Eklenen Tutar (TL)',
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
                await ref.read(databaseProvider).addSavingsContribution(
                      goal: goal,
                      amountKurus: kurus,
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

  Future<void> _showAddAssetDialog(BuildContext context, WidgetRef ref) async {
    final nameCtrl = TextEditingController(text: 'Gram Altın');
    final qtyCtrl = TextEditingController(text: '10');
    final unitPriceCtrl = TextEditingController(text: '3.200');
    final grossRateCtrl = TextEditingController(text: '45');
    var assetType = 'gold';
    var currency = 'XAU';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Yeni Varlık / Yatırım'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: assetType,
                  decoration: const InputDecoration(labelText: 'Varlık Türü'),
                  items: const [
                    DropdownMenuItem(value: 'gold', child: Text('Altın (Gram)')),
                    DropdownMenuItem(value: 'fx', child: Text('Döviz (USD/EUR)')),
                    DropdownMenuItem(
                        value: 'deposit', child: Text('TL Vadeli Mevduat')),
                    DropdownMenuItem(value: 'fund', child: Text('Yatırım Fonu')),
                  ],
                  onChanged: (v) {
                    setLocal(() {
                      assetType = v ?? 'gold';
                      if (assetType == 'deposit') {
                        currency = 'TRY';
                        nameCtrl.text = 'TL Vadeli Mevduat';
                        qtyCtrl.text = '1';
                        unitPriceCtrl.text = '50.000';
                      } else if (assetType == 'fx') {
                        currency = 'USD';
                        nameCtrl.text = 'Amerikan Doları';
                        qtyCtrl.text = '500';
                        unitPriceCtrl.text = '35,00';
                      } else {
                        currency = 'XAU';
                        nameCtrl.text = 'Gram Altın';
                      }
                    });
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Varlık Adı'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: qtyCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: assetType == 'deposit'
                        ? 'Adet (Mevduat için 1 bırak)'
                        : 'Miktar (Adet / Gram)',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: unitPriceCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: assetType == 'deposit'
                        ? 'Mevduat Anapara (TL)'
                        : 'Güncel Birim Fiyat (TL)',
                    prefixText: '₺ ',
                  ),
                ),
                if (assetType == 'deposit') ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: grossRateCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Yıllık Brüt Faiz (%)',
                    ),
                  ),
                ],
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
                final qty =
                    double.tryParse(qtyCtrl.text.replaceAll(',', '.')) ?? 0;
                final unitPrice =
                    MoneyUtils.parseToKurus(unitPriceCtrl.text) ?? 0;
                final annualRate = assetType == 'deposit'
                    ? (double.tryParse(
                              grossRateCtrl.text.replaceAll(',', '.'),
                            ) ??
                            45) /
                        100.0
                    : null;

                if (qty > 0 && unitPrice > 0 && nameCtrl.text.trim().isNotEmpty) {
                  await ref.read(databaseProvider).createAssetHolding(
                        name: nameCtrl.text.trim(),
                        assetType: assetType,
                        currency: currency,
                        quantity: qty,
                        unitPriceTryKurus: unitPrice,
                        annualGrossRate: annualRate,
                        withholdingTaxRate: assetType == 'deposit'
                            ? TrFinanceDefaults.depositWithholdingTaxRate
                            : null,
                      );
                }
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );
  }
}

class _AssetCard extends ConsumerWidget {
  const _AssetCard({required this.asset});

  final AssetHolding asset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final totalTry = (asset.quantity * asset.unitPriceTryKurus).round();
    int? monthlyNetDepositReturn;
    if (asset.assetType == 'deposit' && asset.annualGrossRate != null) {
      final stopaj = asset.withholdingTaxRate ??
          TrFinanceDefaults.depositWithholdingTaxRate;
      final grossMonthly = totalTry * (asset.annualGrossRate! / 12.0);
      monthlyNetDepositReturn = (grossMonthly * (1 - stopaj)).round();
    }

    return Card(
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.savings)),
        title: Text(
          asset.name,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          monthlyNetDepositReturn != null
              ? 'Tahmini Aylık Net Getiri (stopaj sonrası): ${MoneyUtils.formatKurus(monthlyNetDepositReturn)}'
              : '${asset.quantity} × ${MoneyUtils.formatKurus(asset.unitPriceTryKurus)}',
        ),
        trailing: Text(
          MoneyUtils.formatKurus(totalTry),
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: context.berrak.income,
          ),
        ),
        onTap: () => _showUpdatePriceDialog(context, ref, asset),
      ),
    );
  }

  Future<void> _showUpdatePriceDialog(
    BuildContext context,
    WidgetRef ref,
    AssetHolding asset,
  ) async {
    final ctrl = TextEditingController(
      text: (asset.unitPriceTryKurus / 100).toStringAsFixed(2),
    );
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${asset.name} — Güncel Birim Fiyat'),
        content: TextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Yeni Birim Fiyat (TL)',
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
                await ref
                    .read(databaseProvider)
                    .updateAssetUnitPrice(asset.id, kurus);
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Güncelle'),
          ),
        ],
      ),
    );
  }
}
