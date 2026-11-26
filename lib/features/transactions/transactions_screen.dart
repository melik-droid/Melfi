import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../design/tokens.dart';
import '../../core/database/app_database.dart';
import '../../core/database/database_provider.dart';
import '../../core/utils/money.dart';
import 'add_transaction_sheet.dart';

class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key});

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);

  String get _yearMonth =>
      '${_selectedMonth.year}-${_selectedMonth.month.toString().padLeft(2, '0')}';

  void _shiftMonth(int delta) {
    setState(() {
      _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + delta);
    });
  }

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(databaseProvider);
    final accounts = ref.watch(accountsStreamProvider).value ?? const [];
    final categories = ref.watch(categoriesStreamProvider).value ?? const [];
    final recurringRules =
        ref.watch(recurringRulesStreamProvider).value ?? const [];

    final accMap = {for (final a in accounts) a.id: a};
    final catMap = {for (final c in categories) c.id: c};

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Gelir, Gider & Bütçe',
              style: TextStyle(fontWeight: FontWeight.w700)),
          actions: [
            IconButton(
              tooltip: 'Ekstre İçe Aktar',
              icon: const Icon(Icons.upload_file_outlined),
              onPressed: () => context.go('/import'),
            ),
            const SizedBox(width: 8),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Hareketler'),
              Tab(text: 'Aylık Bütçe'),
              Tab(text: 'Tekrarlayanlar'),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => showAddTransactionSheet(context),
          icon: const Icon(Icons.add),
          label: const Text('İşlem'),
        ),
        body: StreamBuilder<List<Transaction>>(
          stream: db.watchTransactionsForMonth(
            _selectedMonth.year,
            _selectedMonth.month,
          ),
          builder: (context, txSnap) {
            final txs = txSnap.data ?? const [];

            return TabBarView(
              children: [
                // 1. HAREKETLER SEKMESİ
                Column(
                  children: [
                    _MonthSelectorBar(
                      month: _selectedMonth,
                      onPrev: () => _shiftMonth(-1),
                      onNext: () => _shiftMonth(1),
                    ),
                    Expanded(
                      child: txs.isEmpty
                          ? const Center(
                              child: Text('Bu ayda henüz işlem kaydı yok.'),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                              itemCount: txs.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 6),
                              itemBuilder: (context, index) {
                                final tx = txs[index];
                                final acc = accMap[tx.accountId];
                                final cat = tx.categoryId != null
                                    ? catMap[tx.categoryId!]
                                    : null;
                                final isIncome = tx.type == 'income';
                                final isTransfer = tx.type == 'transfer' ||
                                    tx.type == 'card_payment';
                                final color = isIncome
                                    ? context.berrak.income
                                    : (isTransfer
                                        ? context.berrak.saving
                                        : context.berrak.debt);

                                return Card(
                                  child: ListTile(
                                    leading: CircleAvatar(
                                      backgroundColor:
                                          color.withValues(alpha: 0.12),
                                      child: Icon(
                                        isIncome
                                            ? Icons.arrow_downward_rounded
                                            : (isTransfer
                                                ? Icons.swap_horiz
                                                : Icons.arrow_upward_rounded),
                                        color: color,
                                        size: 20,
                                      ),
                                    ),
                                    title: Text(
                                      tx.description,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w600),
                                    ),
                                    subtitle: Text(
                                      '${DateFormat('d MMM', 'tr_TR').format(tx.occurredAt)} · ${acc?.name ?? 'Hesap'}${cat != null ? ' · ${cat.name}' : ''}',
                                    ),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          MoneyUtils.formatKurus(
                                            isIncome
                                                ? tx.amountKurus
                                                : (isTransfer
                                                    ? tx.amountKurus
                                                    : -tx.amountKurus),
                                            showSign: !isTransfer,
                                          ),
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            color: color,
                                          ),
                                        ),
                                        IconButton(
                                          icon: const Icon(
                                            Icons.delete_outline,
                                            size: 18,
                                          ),
                                          tooltip: 'Sil',
                                          onPressed: () =>
                                              db.softDeleteTransaction(tx.id),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),

                // 2. AYLIK BÜTÇE SEKMESİ
                _BudgetsTab(
                  yearMonth: _yearMonth,
                  selectedMonth: _selectedMonth,
                  transactions: txs,
                  expenseCategories:
                      categories.where((c) => c.kind == 'expense').toList(),
                  onPrev: () => _shiftMonth(-1),
                  onNext: () => _shiftMonth(1),
                ),

                // 3. TEKRARLAYAN ÖDEMELER SEKMESİ
                _RecurringTab(
                  rules: recurringRules,
                  accMap: accMap,
                  catMap: catMap,
                  selectedMonth: _selectedMonth,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _MonthSelectorBar extends StatelessWidget {
  const _MonthSelectorBar({
    required this.month,
    required this.onPrev,
    required this.onNext,
  });

  final DateTime month;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(onPressed: onPrev, icon: const Icon(Icons.chevron_left)),
          Text(
            DateFormat('MMMM yyyy', 'tr_TR').format(month),
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          IconButton(onPressed: onNext, icon: const Icon(Icons.chevron_right)),
        ],
      ),
    );
  }
}

class _BudgetsTab extends ConsumerWidget {
  const _BudgetsTab({
    required this.yearMonth,
    required this.selectedMonth,
    required this.transactions,
    required this.expenseCategories,
    required this.onPrev,
    required this.onNext,
  });

  final String yearMonth;
  final DateTime selectedMonth;
  final List<Transaction> transactions;
  final List<Category> expenseCategories;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(databaseProvider);
    final spentByCat = <String, int>{};
    for (final t in transactions) {
      if (t.type == 'expense' || t.type == 'interest') {
        final cid = t.categoryId ?? 'cat_exp_other';
        spentByCat[cid] = (spentByCat[cid] ?? 0) + t.amountKurus;
      }
    }

    return StreamBuilder<List<Budget>>(
      stream: db.watchBudgetsForMonth(yearMonth),
      builder: (context, snap) {
        final budgets = snap.data ?? const [];
        final budgetMap = {for (final b in budgets) b.categoryId: b};

        return Column(
          children: [
            _MonthSelectorBar(
              month: selectedMonth,
              onPrev: onPrev,
              onNext: onNext,
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                itemCount: expenseCategories.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final cat = expenseCategories[index];
                  final budget = budgetMap[cat.id];
                  final spent = spentByCat[cat.id] ?? 0;
                  final limit = budget?.limitKurus ?? 0;
                  final ratio = limit > 0 ? (spent / limit).clamp(0.0, 1.0) : 0.0;
                  final overBudget = limit > 0 && spent > limit;

                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                cat.name,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700),
                              ),
                              TextButton(
                                onPressed: () => _showSetBudgetDialog(
                                  context,
                                  db,
                                  cat,
                                  yearMonth,
                                  limit,
                                ),
                                child: Text(limit > 0 ? 'Düzenle' : 'Limit Koy'),
                              ),
                            ],
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Harcanan: ${MoneyUtils.formatKurus(spent)}'),
                              Text(
                                limit > 0
                                    ? 'Limit: ${MoneyUtils.formatKurus(limit)}'
                                    : 'Limit tanımlı değil',
                                style: TextStyle(
                                  color: overBudget ? context.berrak.debt : null,
                                  fontWeight: overBudget
                                      ? FontWeight.w700
                                      : FontWeight.normal,
                                ),
                              ),
                            ],
                          ),
                          if (limit > 0) ...[
                            const SizedBox(height: 8),
                            LinearProgressIndicator(
                              value: ratio,
                              minHeight: 8,
                              borderRadius: BorderRadius.circular(8),
                              color: overBudget
                                  ? context.berrak.debt
                                  : Color(cat.colorHex),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showSetBudgetDialog(
    BuildContext context,
    AppDatabase db,
    Category cat,
    String yearMonth,
    int currentLimit,
  ) async {
    final ctrl = TextEditingController(
      text: currentLimit > 0 ? (currentLimit / 100).toStringAsFixed(0) : '',
    );
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${cat.name} — Aylık Limit'),
        content: TextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Aylık Bütçe (TL)',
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
                await db.upsertBudget(
                  categoryId: cat.id,
                  yearMonth: yearMonth,
                  limitKurus: kurus,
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

class _RecurringTab extends ConsumerWidget {
  const _RecurringTab({
    required this.rules,
    required this.accMap,
    required this.catMap,
    required this.selectedMonth,
  });

  final List<RecurringRule> rules;
  final Map<String, Account> accMap;
  final Map<String, Category> catMap;
  final DateTime selectedMonth;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(databaseProvider);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Otomatik Maaş, Kira & Faturalar',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${DateFormat('MMMM yyyy', 'tr_TR').format(selectedMonth)} için bekleyen düzenli kayıtları tek tıkla işle.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonal(
                  onPressed: () async {
                    final applied = await db.applyDueRecurringRulesForMonth(
                      selectedMonth.year,
                      selectedMonth.month,
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            applied == 0
                                ? 'Bu ay için tüm kurallar zaten uygulanmış.'
                                : '$applied düzenli kayıt eklendi.',
                          ),
                        ),
                      );
                    }
                  },
                  child: const Text('Bu Aya Uygula'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerRight,
          child: OutlinedButton.icon(
            icon: const Icon(Icons.add),
            label: const Text('Yeni Tekrarlayan Kayıt'),
            onPressed: () => _showAddRuleDialog(context, ref),
          ),
        ),
        const SizedBox(height: 10),
        if (rules.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Center(
              child: Text('Maaş, kira, elektrik/internet gibi düzenli kayıt ekle.'),
            ),
          )
        else
          for (final r in rules)
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  child: Text('${r.dayOfMonth}'),
                ),
                title: Text(r.title),
                subtitle: Text(
                  'Her ayın ${r.dayOfMonth}. günü · ${accMap[r.accountId]?.name ?? 'Hesap'}',
                ),
                trailing: Text(
                  MoneyUtils.formatKurus(
                    r.type == 'income' ? r.amountKurus : -r.amountKurus,
                    showSign: true,
                  ),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: r.type == 'income'
                        ? context.berrak.income
                        : context.berrak.debt,
                  ),
                ),
              ),
            ),
      ],
    );
  }

  Future<void> _showAddRuleDialog(BuildContext context, WidgetRef ref) async {
    final accounts = ref.read(accountsStreamProvider).value ?? const [];
    final categories = ref.read(categoriesStreamProvider).value ?? const [];
    if (accounts.isEmpty) return;

    final titleCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    final dayCtrl = TextEditingController(text: '15');
    var type = 'expense';
    var accountId = accounts.first.id;
    String? catId = categories.where((c) => c.kind == 'expense').firstOrNull?.id;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Yeni Tekrarlayan Kayıt'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'expense', label: Text('Gider')),
                    ButtonSegment(value: 'income', label: Text('Gelir')),
                  ],
                  selected: {type},
                  onSelectionChanged: (s) => setLocal(() {
                    type = s.first;
                    catId = categories
                        .where((c) => c.kind == type)
                        .firstOrNull
                        ?.id;
                  }),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Başlık (örn. Maaş, Ev Kirası)',
                  ),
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
                const SizedBox(height: 10),
                TextField(
                  controller: dayCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Ayın Günü (1-31)',
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: accountId,
                  decoration: const InputDecoration(labelText: 'Hesap'),
                  items: [
                    for (final a in accounts)
                      DropdownMenuItem(value: a.id, child: Text(a.name)),
                  ],
                  onChanged: (v) => setLocal(() => accountId = v ?? accountId),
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
                final kurus = MoneyUtils.parseToKurus(amountCtrl.text) ?? 0;
                final day = int.tryParse(dayCtrl.text) ?? 1;
                if (titleCtrl.text.trim().isNotEmpty && kurus > 0) {
                  await ref.read(databaseProvider).createRecurringRule(
                        title: titleCtrl.text.trim(),
                        type: type,
                        accountId: accountId,
                        categoryId: catId,
                        amountKurus: kurus,
                        dayOfMonth: day,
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
