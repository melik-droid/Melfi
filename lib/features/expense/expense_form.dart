import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/shortcuts.dart';
import '../../core/database/app_database.dart';
import '../../core/database/database_provider.dart';
import '../../core/financial_engine/cash_flow_engine.dart';
import '../../core/utils/money.dart';
import '../../design/design.dart';
import '../home/home_providers.dart';
import 'category_icons.dart';
import 'expense_actions.dart';

const List<int> _installmentOptions = [1, 2, 3, 6, 9, 12];

const Set<String> _paymentAccountTypes = {
  'cash',
  'checking',
  'kmh',
  'credit_card',
};

const List<String> _expenseCategorySeedOrder = [
  'cat_exp_market',
  'cat_exp_housing',
  'cat_exp_bills',
  'cat_exp_dining',
  'cat_exp_transport',
  'cat_exp_shopping',
  'cat_exp_health',
  'cat_exp_interest',
  'cat_exp_other',
];

class _SubmitExpenseIntent extends Intent {
  const _SubmitExpenseIntent();
}

class _SelectCategoryIntent extends Intent {
  const _SelectCategoryIntent(this.index);

  final int index;
}

class _SelectCategoryAction extends Action<_SelectCategoryIntent> {
  _SelectCategoryAction(this.onSelect);

  final void Function(int index) onSelect;

  @override
  bool isEnabled(_SelectCategoryIntent intent) => !isEditingText();

  @override
  Object? invoke(_SelectCategoryIntent intent) {
    onSelect(intent.index);
    return null;
  }
}

class ExpenseForm extends ConsumerStatefulWidget {
  const ExpenseForm({
    super.key,
    required this.onSaved,
    this.keyboardMode = false,
    this.initial,
    this.editing,
  });

  final void Function(SavedExpense saved) onSaved;
  final bool keyboardMode;
  final ExpenseDraft? initial;
  final SavedExpense? editing;

  @override
  ConsumerState<ExpenseForm> createState() => _ExpenseFormState();
}

class _ExpenseFormState extends ConsumerState<ExpenseForm> {
  final TextEditingController _amountController = TextEditingController();
  late DateTime _date;
  String? _selectedCategoryId;
  String? _selectedAccountId;
  int _installments = 1;
  bool _saving = false;

  List<Category> _orderedCategories = const [];
  List<Account> _eligibleAccounts = const [];
  Account? _activeAccount;

  @override
  void initState() {
    super.initState();
    final init = widget.initial;
    if (init != null) {
      final text = _formatInitialAmount(init.amountKurus);
      _amountController.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
      _date = _dateOnly(init.date);
      _selectedCategoryId = init.categoryId;
      _selectedAccountId = init.accountId;
      _installments = init.installments >= 1 ? init.installments : 1;
    } else {
      _date = _dateOnly(ref.read(todayProvider));
    }
    _amountController.addListener(_onAmountChanged);
  }

  String _formatInitialAmount(int kurus) {
    if (kurus <= 0) return '';
    final whole = kurus ~/ 100;
    final frac = kurus % 100;
    if (frac == 0) return '$whole';
    return '$whole,${frac.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _amountController.removeListener(_onAmountChanged);
    _amountController.dispose();
    super.dispose();
  }

  void _onAmountChanged() {
    setState(() {});
  }

  DateTime _dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  String _shortMonthTr(DateTime date) {
    final raw = DateFormat('MMM', 'tr_TR').format(date);
    if (raw.isEmpty) return raw;
    return '${raw[0].toUpperCase()}${raw.substring(1)}';
  }

  int? get _parsedAmountKurus =>
      MoneyUtils.parseToKurus(_amountController.text);

  bool get _hasValidAmount {
    final kurus = _parsedAmountKurus;
    return kurus != null && kurus > 0;
  }

  List<Category> _sortExpenseCategories(
    List<Category> allCategories,
    List<Transaction> recentTransactions,
  ) {
    final counts = <String, int>{};
    for (final tx in recentTransactions) {
      if (tx.deletedAt != null || tx.type != 'expense') continue;
      final catId = tx.categoryId;
      if (catId != null) {
        counts[catId] = (counts[catId] ?? 0) + 1;
      }
    }

    final expenses = allCategories
        .where((c) => c.kind == 'expense' && c.deletedAt == null)
        .toList();

    final originalIndex = <String, int>{
      for (var i = 0; i < expenses.length; i++) expenses[i].id: i,
    };

    int seedRank(String id) {
      final idx = _expenseCategorySeedOrder.indexOf(id);
      return idx == -1 ? _expenseCategorySeedOrder.length : idx;
    }

    expenses.sort((a, b) {
      final countDiff = (counts[b.id] ?? 0).compareTo(counts[a.id] ?? 0);
      if (countDiff != 0) return countDiff;
      final seedDiff = seedRank(a.id).compareTo(seedRank(b.id));
      if (seedDiff != 0) return seedDiff;
      return (originalIndex[a.id] ?? 0).compareTo(originalIndex[b.id] ?? 0);
    });

    return expenses;
  }

  Account? _resolveActiveAccount(
    List<Account> eligible,
    List<Transaction> recentTransactions,
  ) {
    if (eligible.isEmpty) return null;
    if (_selectedAccountId != null) {
      for (final acc in eligible) {
        if (acc.id == _selectedAccountId) return acc;
      }
    }

    final eligibleById = {for (final acc in eligible) acc.id: acc};
    for (final tx in recentTransactions) {
      if (tx.deletedAt != null || tx.type != 'expense') continue;
      final match = eligibleById[tx.accountId];
      if (match != null) return match;
    }

    for (final acc in eligible) {
      if (acc.type == 'cash') return acc;
    }
    return eligible.first;
  }

  bool _supportsTrLocale(BuildContext context) {
    final loc = context.findAncestorWidgetOfExactType<Localizations>();
    if (loc == null) return false;
    return loc.delegates.every((d) => d.isSupported(const Locale('tr')));
  }

  Future<void> _pickDate() async {
    final today = _dateOnly(ref.read(todayProvider));
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(today.year + 5, 12, 31),
      locale: _supportsTrLocale(context) ? const Locale('tr') : null,
    );
    if (picked != null && mounted) {
      setState(() => _date = _dateOnly(picked));
    }
  }

  void _selectCategoryByIndex(int index) {
    if (index < 0 || index >= _orderedCategories.length) return;
    setState(() {
      _selectedCategoryId = _orderedCategories[index].id;
    });
  }

  Future<void> _submit() async {
    if (_saving) return;
    final amountKurus = _parsedAmountKurus;
    final account = _activeAccount;
    if (amountKurus == null || amountKurus <= 0 || account == null) return;

    Category? category;
    if (_selectedCategoryId != null) {
      for (final c in _orderedCategories) {
        if (c.id == _selectedCategoryId) {
          category = c;
          break;
        }
      }
    }

    final isCreditCard = account.type == 'credit_card';
    final initial = widget.initial;
    final DateTime resolvedDate;
    if (initial != null && _date == _dateOnly(initial.date)) {
      resolvedDate = initial.date;
    } else if (_date == _dateOnly(DateTime.now())) {
      // Keep the time of day for today's entries so the list stays in
      // entry order; picked past days stay at midnight.
      resolvedDate = DateTime.now();
    } else {
      resolvedDate = _date;
    }
    final String? resolvedCategoryName =
        (initial != null &&
            initial.categoryName != null &&
            _selectedCategoryId == initial.categoryId)
        ? initial.categoryName
        : category?.name;

    // Keep a real merchant description (e.g. an imported "MIGROS SANAL"),
    // but not one that was only the old category's name: that one should
    // follow the newly chosen category.
    String? resolvedDescription = initial?.description;
    if (resolvedDescription != null) {
      String? initialCategoryName;
      for (final c in _orderedCategories) {
        if (c.id == initial!.categoryId) initialCategoryName = c.name;
      }
      if (resolvedDescription == 'Harcama' ||
          resolvedDescription == initialCategoryName) {
        resolvedDescription = null;
      }
    }

    final draft = ExpenseDraft(
      amountKurus: amountKurus,
      date: resolvedDate,
      accountId: account.id,
      categoryId: category?.id,
      categoryName: resolvedCategoryName,
      description: resolvedDescription,
      installments: isCreditCard ? _installments : 1,
    );

    setState(() => _saving = true);
    try {
      final db = ref.read(databaseProvider);
      final editing = widget.editing;
      final saved = editing != null
          ? await replaceExpense(db, editing, draft, isCreditCard: isCreditCard)
          : await saveExpense(db, draft, isCreditCard: isCreditCard);
      widget.onSaved(saved);
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    final today = _dateOnly(ref.watch(todayProvider));
    final yesterday = today.subtract(const Duration(days: 1));

    final accounts =
        ref.watch(accountsStreamProvider).value ?? const <Account>[];
    final categories =
        ref.watch(categoriesStreamProvider).value ?? const <Category>[];
    final recentTransactions =
        ref.watch(recentTransactionsStreamProvider).value ??
        const <Transaction>[];
    final cards =
        ref.watch(creditCardsStreamProvider).value ??
        const <(Account, CreditCardProfile)>[];
    final cashFlowInputs =
        ref.watch(cashFlowInputsProvider).value ??
        CashFlowInputs(today: today, cards: cards);

    _orderedCategories = _sortExpenseCategories(categories, recentTransactions);
    _eligibleAccounts = accounts
        .where(
          (a) =>
              !a.isArchived &&
              a.deletedAt == null &&
              _paymentAccountTypes.contains(a.type),
        )
        .toList(growable: false);
    _activeAccount = _resolveActiveAccount(
      _eligibleAccounts,
      recentTransactions,
    );

    final isCreditCard = _activeAccount?.type == 'credit_card';
    CreditCardProfile? selectedCardProfile;
    if (isCreditCard && _activeAccount != null) {
      for (final (acc, profile) in cards) {
        if (acc.id == _activeAccount!.id) {
          selectedCardProfile = profile;
          break;
        }
      }
    }

    final amountKurus = _parsedAmountKurus;
    final canSave = !_saving && _hasValidAmount && _activeAccount != null;

    InstallmentPreview? preview;
    if (isCreditCard &&
        _installments > 1 &&
        amountKurus != null &&
        amountKurus > 0 &&
        selectedCardProfile != null) {
      preview = CashFlowEngine.installmentPreview(
        totalKurus: amountKurus,
        count: _installments,
        purchaseDate: _date,
        card: selectedCardProfile,
        inputs: cashFlowInputs,
      );
    }

    final isTodaySelected = _date == today;
    final isYesterdaySelected = _date == yesterday;
    final isCustomDateSelected = !isTodaySelected && !isYesterdaySelected;
    final customDateLabel = isCustomDateSelected
        ? '${_date.day} ${_shortMonthTr(_date)}'
        : 'Tarih seç';

    final amountStyle = TextStyle(
      fontSize: 40,
      fontWeight: FontWeight.w600,
      color: tokens.text,
      height: 1.15,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    Widget formContent = FocusTraversalGroup(
      policy: OrderedTraversalPolicy(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Amount field
          FocusTraversalOrder(
            order: const NumericFocusOrder(100),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text('₺', style: amountStyle.copyWith(color: tokens.muted)),
                const SizedBox(width: 6),
                Expanded(
                  child: TextField(
                    key: const Key('amountField'),
                    controller: _amountController,
                    autofocus: true,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _submit(),
                    style: amountStyle,
                    cursorColor: tokens.accent,
                    decoration: InputDecoration(
                      hintText: '0,00',
                      hintStyle: amountStyle.copyWith(
                        color: tokens.muted.withValues(alpha: 0.45),
                      ),
                      filled: false,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 4),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 2. Date chips
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FocusTraversalOrder(
                order: const NumericFocusOrder(200),
                child: _SelectableChip(
                  label: 'Bugün',
                  selected: isTodaySelected,
                  onTap: () => setState(() => _date = today),
                ),
              ),
              FocusTraversalOrder(
                order: const NumericFocusOrder(201),
                child: _SelectableChip(
                  label: 'Dün',
                  selected: isYesterdaySelected,
                  onTap: () => setState(() => _date = yesterday),
                ),
              ),
              FocusTraversalOrder(
                order: const NumericFocusOrder(202),
                child: _SelectableChip(
                  label: customDateLabel,
                  icon: Ph.calendarBlank,
                  selected: isCustomDateSelected,
                  onTap: _pickDate,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // 3. Category chips
          _FieldLabel('Kategori'),
          const SizedBox(height: 8),
          Wrap(
            key: const Key('categoryChips'),
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < _orderedCategories.length; i++)
                FocusTraversalOrder(
                  order: NumericFocusOrder(300 + i.toDouble()),
                  child: _SelectableChip(
                    label: _orderedCategories[i].name,
                    icon: categoryIcon(_orderedCategories[i].id),
                    keyHint: widget.keyboardMode && i < 5 ? '${i + 1}' : null,
                    selected: _selectedCategoryId == _orderedCategories[i].id,
                    onTap: () {
                      final id = _orderedCategories[i].id;
                      setState(() {
                        _selectedCategoryId = _selectedCategoryId == id
                            ? null
                            : id;
                      });
                    },
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),

          // 4. Payment method chips
          _FieldLabel('Ödeme yöntemi'),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < _eligibleAccounts.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  FocusTraversalOrder(
                    order: NumericFocusOrder(400 + i.toDouble()),
                    child: _SelectableChip(
                      label: _eligibleAccounts[i].name,
                      icon: _eligibleAccounts[i].type == 'credit_card'
                          ? Ph.creditCard
                          : null,
                      selected: _activeAccount?.id == _eligibleAccounts[i].id,
                      onTap: () {
                        final acc = _eligibleAccounts[i];
                        setState(() {
                          _selectedAccountId = acc.id;
                          if (acc.type != 'credit_card') {
                            _installments = 1;
                          }
                        });
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),

          // 5. Installments (credit cards only)
          if (isCreditCard) ...[
            const SizedBox(height: 20),
            _FieldLabel('Taksit'),
            const SizedBox(height: 8),
            Container(
              key: const Key('installmentPicker'),
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: tokens.raised,
                borderRadius: BorderRadius.circular(BerrakRadius.button),
              ),
              child: Row(
                children: [
                  for (var i = 0; i < _installmentOptions.length; i++)
                    Expanded(
                      child: FocusTraversalOrder(
                        order: NumericFocusOrder(500 + i.toDouble()),
                        child: _InstallmentSegment(
                          label: _installmentOptions[i] == 1
                              ? 'Tek'
                              : '${_installmentOptions[i]}',
                          selected: _installments == _installmentOptions[i],
                          onTap: () => setState(
                            () => _installments = _installmentOptions[i],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (preview != null) ...[
              const SizedBox(height: 10),
              Text(
                'Aylık ${MoneyUtils.formatKurus(preview.monthlyKurus)}'
                ' · İlk taksit ${preview.firstPaymentDate.day} '
                '${_shortMonthTr(preview.firstPaymentDate)}',
                key: const Key('installmentPreview'),
                style: TextStyle(
                  fontSize: 13,
                  color: tokens.muted,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (preview.exceedsIncomeShare) ...[
                const SizedBox(height: 4),
                Text(
                  "Taksitler gelirinin %20'sini aşıyor.",
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: tokens.debt,
                  ),
                ),
              ],
            ],
          ],
          const SizedBox(height: 24),

          // 6. Save button
          FocusTraversalOrder(
            order: const NumericFocusOrder(600),
            child: SizedBox(
              height: 52,
              width: double.infinity,
              child: FilledButton(
                key: const Key('saveExpense'),
                onPressed: canSave ? _submit : null,
                style: FilledButton.styleFrom(
                  backgroundColor: tokens.accent,
                  foregroundColor: tokens.onAccent,
                  disabledBackgroundColor: tokens.raised,
                  disabledForegroundColor: tokens.muted,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(BerrakRadius.button),
                  ),
                  // Derive from the theme so the label keeps Geist; a bare
                  // TextStyle here drops the font family.
                  textStyle: Theme.of(context).textTheme.labelLarge
                      ?.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
                ),
                child: const Text('Kaydet'),
              ),
            ),
          ),
        ],
      ),
    );

    if (widget.keyboardMode) {
      formContent = Shortcuts(
        shortcuts: const <ShortcutActivator, Intent>{
          SingleActivator(LogicalKeyboardKey.enter): _SubmitExpenseIntent(),
          SingleActivator(LogicalKeyboardKey.numpadEnter):
              _SubmitExpenseIntent(),
          SingleActivator(LogicalKeyboardKey.digit1): _SelectCategoryIntent(0),
          SingleActivator(LogicalKeyboardKey.digit2): _SelectCategoryIntent(1),
          SingleActivator(LogicalKeyboardKey.digit3): _SelectCategoryIntent(2),
          SingleActivator(LogicalKeyboardKey.digit4): _SelectCategoryIntent(3),
          SingleActivator(LogicalKeyboardKey.digit5): _SelectCategoryIntent(4),
        },
        child: Actions(
          actions: <Type, Action<Intent>>{
            _SubmitExpenseIntent: CallbackAction<_SubmitExpenseIntent>(
              onInvoke: (_) {
                _submit();
                return null;
              },
            ),
            _SelectCategoryIntent: _SelectCategoryAction(
              _selectCategoryByIndex,
            ),
          },
          child: formContent,
        ),
      );
    }

    return formContent;
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    return Text(
      text,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: tokens.muted,
      ),
    );
  }
}

class _SelectableChip extends StatefulWidget {
  const _SelectableChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.keyHint,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final String? keyHint;

  @override
  State<_SelectableChip> createState() => _SelectableChipState();
}

class _SelectableChipState extends State<_SelectableChip> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    final bgColor = widget.selected ? tokens.accentSoft : tokens.raised;
    final fgColor = widget.selected ? tokens.accent : tokens.text;
    final iconColor = widget.selected ? tokens.accent : tokens.muted;
    final borderColor = _focused
        ? tokens.accent
        : (widget.selected
              ? tokens.accent.withValues(alpha: 0.25)
              : Colors.transparent);

    return FocusableActionDetector(
      onShowFocusHighlight: (focused) {
        if (_focused != focused) setState(() => _focused = focused);
      },
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            widget.onTap();
            return null;
          },
        ),
      },
      child: Semantics(
        button: true,
        selected: widget.selected,
        label: widget.label,
        child: Pressable(
          onTap: widget.onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(BerrakRadius.chip),
              border: Border.all(color: borderColor, width: _focused ? 1.5 : 1),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.icon != null) ...[
                  PhIcon(widget.icon!, size: 15, color: iconColor),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: widget.selected
                          ? FontWeight.w600
                          : FontWeight.w500,
                      color: fgColor,
                    ),
                  ),
                ),
                if (widget.keyHint != null) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: widget.selected
                          ? tokens.accent.withValues(alpha: 0.14)
                          : tokens.surf,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: KeyLabel(
                      widget.keyHint!,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: widget.selected ? tokens.accent : tokens.muted,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InstallmentSegment extends StatefulWidget {
  const _InstallmentSegment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_InstallmentSegment> createState() => _InstallmentSegmentState();
}

class _InstallmentSegmentState extends State<_InstallmentSegment> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    return FocusableActionDetector(
      onShowFocusHighlight: (focused) {
        if (_focused != focused) setState(() => _focused = focused);
      },
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            widget.onTap();
            return null;
          },
        ),
      },
      child: Semantics(
        button: true,
        selected: widget.selected,
        label: widget.label,
        child: Pressable(
          onTap: widget.onTap,
          child: Container(
            height: 36,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              color: widget.selected ? tokens.accentSoft : Colors.transparent,
              borderRadius: BorderRadius.circular(BerrakRadius.button - 3),
              border: _focused
                  ? Border.all(color: tokens.accent, width: 1.5)
                  : null,
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                widget.label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: widget.selected
                      ? FontWeight.w600
                      : FontWeight.w500,
                  color: widget.selected ? tokens.accent : tokens.text,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
