import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/database/database_provider.dart';
import '../../core/utils/money.dart';

Future<void> showAddTransactionSheet(
  BuildContext context, {
  String initialType = 'expense',
  String? preselectedAccountId,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => AddTransactionSheet(
      initialType: initialType,
      preselectedAccountId: preselectedAccountId,
    ),
  );
}

class AddTransactionSheet extends ConsumerStatefulWidget {
  const AddTransactionSheet({
    super.key,
    required this.initialType,
    this.preselectedAccountId,
  });

  final String initialType;
  final String? preselectedAccountId;

  @override
  ConsumerState<AddTransactionSheet> createState() =>
      _AddTransactionSheetState();
}

class _AddTransactionSheetState extends ConsumerState<AddTransactionSheet> {
  final _formKey = GlobalKey<FormState>();
  final _amountCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  late String _type = widget.initialType;
  String? _accountId;
  String? _counterpartyAccountId;
  String? _categoryId;
  DateTime _date = DateTime.now();
  bool _isFixed = false;
  int _installments = 1;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _accountId = widget.preselectedAccountId;
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _descCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final amountKurus = MoneyUtils.parseToKurus(_amountCtrl.text);
    if (amountKurus == null || amountKurus <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Geçerli bir pozitif tutar girin.')),
      );
      return;
    }
    if (_accountId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lütfen bir hesap seçin.')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final db = ref.read(databaseProvider);
      final accounts = ref.read(accountsStreamProvider).value ?? const [];
      final selectedAcc = accounts.where((a) => a.id == _accountId).firstOrNull;

      if (_type == 'expense' &&
          selectedAcc?.type == 'credit_card' &&
          _installments > 1) {
        await db.createInstallmentPurchase(
          cardAccountId: _accountId!,
          description: _descCtrl.text.trim(),
          totalAmountKurus: amountKurus,
          installmentCount: _installments,
          purchaseDate: _date,
          categoryId: _categoryId,
        );
      } else {
        await db.recordTransaction(
          accountId: _accountId!,
          counterpartyAccountId:
              (_type == 'transfer' || _type == 'card_payment')
                  ? _counterpartyAccountId
                  : null,
          categoryId: (_type == 'income' || _type == 'expense')
              ? _categoryId
              : null,
          type: _type,
          amountKurus: amountKurus,
          occurredAt: _date,
          description: _descCtrl.text.trim(),
          note: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
          isFixed: _isFixed,
        );
      }

      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(accountsStreamProvider).value ?? const [];
    final categories = ref.watch(categoriesStreamProvider).value ?? const [];

    _accountId ??= accounts.firstOrNull?.id;
    final selectedAcc = accounts.where((a) => a.id == _accountId).firstOrNull;
    final isCardSelected = selectedAcc?.type == 'credit_card';

    final filteredCategories = categories
        .where((c) => c.kind == (_type == 'income' ? 'income' : 'expense'))
        .toList();

    if (_categoryId != null &&
        !filteredCategories.any((c) => c.id == _categoryId)) {
      _categoryId = null;
    }
    _categoryId ??= filteredCategories.firstOrNull?.id;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 24,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Yeni İşlem Ekle',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 14),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'expense', label: Text('Gider')),
                  ButtonSegment(value: 'income', label: Text('Gelir')),
                  ButtonSegment(value: 'card_payment', label: Text('Kart Öde')),
                  ButtonSegment(value: 'transfer', label: Text('Transfer')),
                ],
                selected: {_type},
                onSelectionChanged: (set) {
                  setState(() {
                    _type = set.first;
                    _installments = 1;
                  });
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _amountCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Tutar (TL)',
                  hintText: 'Örn. 1.250,50',
                  prefixText: '₺ ',
                ),
                validator: (v) =>
                    (v == null || MoneyUtils.parseToKurus(v) == null)
                        ? 'Geçerli tutar girin'
                        : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descCtrl,
                decoration: const InputDecoration(
                  labelText: 'Açıklama',
                  hintText: 'Örn. Migros alışverişi, Maaş, Kart ödemesi',
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Açıklama gerekli' : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _accountId,
                decoration: InputDecoration(
                  labelText: (_type == 'transfer' || _type == 'card_payment')
                      ? 'Kaynak Hesap (Ödeyen)'
                      : 'Hesap / Kart',
                ),
                items: [
                  for (final a in accounts)
                    DropdownMenuItem(
                      value: a.id,
                      child: Text(
                        '${a.name} (${MoneyUtils.formatKurus(a.balanceKurus, compactDecimalsIfZero: true)})',
                      ),
                    ),
                ],
                onChanged: (val) => setState(() {
                  _accountId = val;
                  _installments = 1;
                }),
              ),
              if (_type == 'transfer' || _type == 'card_payment') ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _counterpartyAccountId,
                  decoration: InputDecoration(
                    labelText: _type == 'card_payment'
                        ? 'Ödeme Yapılacak Kredi Kartı'
                        : 'Hedef Hesap',
                  ),
                  items: [
                    for (final a in accounts.where((x) => x.id != _accountId))
                      DropdownMenuItem(
                        value: a.id,
                        child: Text(a.name),
                      ),
                  ],
                  validator: (v) => v == null ? 'Hedef hesap seçin' : null,
                  onChanged: (val) =>
                      setState(() => _counterpartyAccountId = val),
                ),
              ],
              if (_type == 'income' || _type == 'expense') ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _categoryId,
                  decoration: const InputDecoration(labelText: 'Kategori'),
                  items: [
                    for (final c in filteredCategories)
                      DropdownMenuItem(value: c.id, child: Text(c.name)),
                  ],
                  onChanged: (val) => setState(() => _categoryId = val),
                ),
              ],
              if (_type == 'expense' && isCardSelected) ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: _installments,
                  decoration: const InputDecoration(labelText: 'Taksit Sayısı'),
                  items: const [1, 2, 3, 4, 6, 9, 12]
                      .map(
                        (n) => DropdownMenuItem(
                          value: n,
                          child: Text(n == 1 ? 'Tek Çekim' : '$n Taksit'),
                        ),
                      )
                      .toList(),
                  onChanged: (val) => setState(() => _installments = val ?? 1),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.calendar_today, size: 16),
                      label: Text(DateFormat('d MMM yyyy', 'tr_TR').format(_date)),
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _date,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2035),
                        );
                        if (picked != null) setState(() => _date = picked);
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  if (_type == 'expense')
                    FilterChip(
                      label: const Text('Sabit Gider'),
                      selected: _isFixed,
                      onSelected: (v) => setState(() => _isFixed = v),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _saving ? null : _submit,
                icon: const Icon(Icons.check),
                label: Text(_saving ? 'Kaydediliyor...' : 'Kaydet'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
