import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/database/app_database.dart';
import '../../core/database/database_provider.dart';
import '../../core/utils/money.dart';
import '../../design/design.dart';
import '../expense/category_icons.dart';
import '../expense/expense_actions.dart';
import '../expense/expense_entry.dart';
import '../home/home_providers.dart';
import '../home/widgets/month_picker.dart';
import 'logic/moves.dart';

/// Berrak Hareketler ekranı (`/money/moves`).
class MovesScreen extends ConsumerStatefulWidget {
  const MovesScreen({super.key});

  @override
  ConsumerState<MovesScreen> createState() => _MovesScreenState();
}

class _MovesScreenState extends ConsumerState<MovesScreen> {
  final TextEditingController _searchController = TextEditingController();
  late DateTime _month;
  String _query = '';
  String? _accountId;
  String? _categoryId;
  final Set<String> _dismissedIds = <String>{};

  @override
  void initState() {
    super.initState();
    final today = ref.read(todayProvider);
    _month = DateTime(today.year, today.month, 1);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _previousMonth() {
    setState(() {
      _month = DateTime(_month.year, _month.month - 1, 1);
    });
  }

  void _nextMonth() {
    setState(() {
      _month = DateTime(_month.year, _month.month + 1, 1);
    });
  }

  Future<void> _pickAccount(List<Account> accounts) async {
    final activeAccounts = [
      for (final a in accounts)
        if (!a.isArchived && a.deletedAt == null) a,
    ];
    final chosen = await _showChooserSheet<String?>(
      context,
      title: 'Tüm kartlar',
      options: [
        const _ChooserOption<String?>(
          value: null,
          label: 'Tüm kartlar',
        ),
        for (final acc in activeAccounts)
          _ChooserOption<String?>(
            value: acc.id,
            label: acc.name,
            icon: acc.type == 'credit_card' ? Ph.creditCard : Ph.wallet,
          ),
      ],
      selectedValue: _accountId,
    );
    if (chosen != null && mounted) {
      setState(() => _accountId = chosen.value);
    }
  }

  Future<void> _pickCategory(List<Category> categories) async {
    final activeCategories = [
      for (final c in categories)
        if (c.deletedAt == null) c,
    ];
    final chosen = await _showChooserSheet<String?>(
      context,
      title: 'Tüm kategoriler',
      options: [
        const _ChooserOption<String?>(
          value: null,
          label: 'Tüm kategoriler',
        ),
        for (final cat in activeCategories)
          _ChooserOption<String?>(
            value: cat.id,
            label: cat.name,
            icon: categoryIcon(cat.id),
          ),
      ],
      selectedValue: _categoryId,
    );
    if (chosen != null && mounted) {
      setState(() => _categoryId = chosen.value);
    }
  }

  void _handleDelete(Transaction tx) {
    final db = ref.read(databaseProvider);
    final saved = savedExpenseOf(tx);
    setState(() {
      _dismissedIds.add(tx.id);
    });
    unawaited(deleteExpense(db, saved));
    showUndoToast(
      context,
      message: 'Silindi',
      onUndo: () {
        if (mounted) {
          setState(() {
            _dismissedIds.remove(tx.id);
          });
        }
        unawaited(restoreExpense(db, saved));
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    final isWide = MediaQuery.sizeOf(context).width >= BerrakBreakpoints.wide;
    final bottomPadding = MediaQuery.paddingOf(context).bottom + 96;

    final txsAsync = ref.watch(monthTransactionsProvider(_month));
    final accounts =
        ref.watch(accountsStreamProvider).value ?? const <Account>[];
    final categories =
        ref.watch(categoriesStreamProvider).value ?? const <Category>[];
    final reviewCount = ref.watch(reviewCountProvider).value ?? 0;

    final accountById = {for (final a in accounts) a.id: a};
    final categoryById = {for (final c in categories) c.id: c};

    final selectedAccountName = _accountId != null
        ? accountById[_accountId]?.name
        : null;
    final selectedCategoryName = _categoryId != null
        ? categoryById[_categoryId]?.name
        : null;

    final rawTxs = txsAsync.value ?? const <Transaction>[];
    final visibleTxs = [
      for (final tx in rawTxs)
        if (!_dismissedIds.contains(tx.id)) tx,
    ];
    final groups = groupMoves(
      visibleTxs,
      MoveFilter(
        query: _query,
        accountId: _accountId,
        categoryId: _categoryId,
        month: _month,
      ),
    );

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _MovesTopBar(
          month: _month,
          onBack: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/money');
            }
          },
          onPreviousMonth: _previousMonth,
          onNextMonth: _nextMonth,
        ),
        const SizedBox(height: 16),
        _SearchField(
          controller: _searchController,
          query: _query,
          onChanged: (value) => setState(() => _query = value),
          onClear: () {
            _searchController.clear();
            setState(() => _query = '');
          },
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _FilterChip(
                label: selectedAccountName ?? 'Tüm kartlar',
                active: _accountId != null,
                onTap: () => _pickAccount(accounts),
              ),
              const SizedBox(width: 8),
              _FilterChip(
                label: selectedCategoryName ?? 'Tüm kategoriler',
                active: _categoryId != null,
                onTap: () => _pickCategory(categories),
              ),
            ],
          ),
        ),
        if (reviewCount > 0) ...[
          const SizedBox(height: 16),
          _InboxBanner(
            count: reviewCount,
            onTap: () => context.push('/money/inbox'),
          ),
        ],
        const SizedBox(height: 20),
        if (txsAsync.isLoading && rawTxs.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (groups.isEmpty)
          SurfaceBox(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            child: Text(
              'Bu ay hareket yok.',
              style: TextStyle(fontSize: 14, color: tokens.muted),
            ),
          )
        else
          for (var g = 0; g < groups.length; g++) ...[
            if (g > 0) const SizedBox(height: 20),
            _DayGroupSection(
              group: groups[g],
              accountById: accountById,
              onTapExpense: (tx) => showExpenseEntry(context, edit: tx),
              onDelete: _handleDelete,
            ),
          ],
      ],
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
                    constraints: const BoxConstraints(maxWidth: 840),
                    child: content,
                  ),
                ),
              )
            : SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(20, 12, 20, bottomPadding),
                child: content,
              ),
      ),
    );
  }
}

class _MovesTopBar extends StatelessWidget {
  const _MovesTopBar({
    required this.month,
    required this.onBack,
    required this.onPreviousMonth,
    required this.onNextMonth,
  });

  final DateTime month;
  final VoidCallback onBack;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    return Row(
      children: [
        Pressable(
          semanticLabel: 'Geri',
          onTap: onBack,
          child: const Padding(
            padding: EdgeInsets.all(4),
            child: PhIcon(Ph.caretLeft, size: 22),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            'Hareketler',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: tokens.text,
            ),
          ),
        ),
        const SizedBox(width: 4),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 176),
          child: MonthPicker(
            month: month,
            onPrevious: onPreviousMonth,
            onNext: onNextMonth,
          ),
        ),
      ],
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.query,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final String query;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    return Container(
      decoration: BoxDecoration(
        color: tokens.surf,
        borderRadius: BorderRadius.circular(BerrakRadius.button),
        border: Border.all(color: tokens.line),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          PhIcon(Ph.magnifyingGlass, size: 18, color: tokens.muted),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              key: const Key('moveSearch'),
              controller: controller,
              onChanged: onChanged,
              style: TextStyle(fontSize: 15, color: tokens.text),
              cursorColor: tokens.accent,
              decoration: InputDecoration(
                hintText: 'Ara',
                hintStyle: TextStyle(fontSize: 15, color: tokens.muted),
                filled: false,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
            ),
          ),
          if (query.isNotEmpty)
            Pressable(
              semanticLabel: 'Temizle',
              onTap: onClear,
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: PhIcon(Ph.x, size: 16, color: tokens.muted),
              ),
            ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    final bg = active ? tokens.accentSoft : tokens.surf;
    final fg = active ? tokens.accent : tokens.text;
    final border = active
        ? tokens.accent.withValues(alpha: 0.25)
        : tokens.line;

    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(BerrakRadius.chip),
          border: Border.all(color: border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                color: fg,
              ),
            ),
            const SizedBox(width: 6),
            PhIcon(
              Ph.caretDown,
              size: 14,
              color: active ? tokens.accent : tokens.muted,
            ),
          ],
        ),
      ),
    );
  }
}

class _InboxBanner extends StatelessWidget {
  const _InboxBanner({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    return Pressable(
      key: const Key('inboxBanner'),
      onTap: onTap,
      semanticLabel: 'İncelenecekler · $count',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: tokens.accentSoft,
          borderRadius: BorderRadius.circular(BerrakRadius.button),
        ),
        child: Row(
          children: [
            PhIcon(Ph.tray, size: 18, color: tokens.accent),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'İncelenecekler · $count',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: tokens.accent,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            PhIcon(Ph.caretRight, size: 16, color: tokens.accent),
          ],
        ),
      ),
    );
  }
}

class _DayGroupSection extends StatelessWidget {
  const _DayGroupSection({
    required this.group,
    required this.accountById,
    required this.onTapExpense,
    required this.onDelete,
  });

  final DayGroup group;
  final Map<String, Account> accountById;
  final ValueChanged<Transaction> onTapExpense;
  final ValueChanged<Transaction> onDelete;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    final dayLabel = DateFormat('d MMMM EEEE', 'tr_TR').format(group.day);
    final totalLabel = MoneyUtils.formatKurus(group.totalKurus, showSign: true);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  dayLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: tokens.muted,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                totalLabel,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: tokens.muted,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: tokens.surf,
            borderRadius: BorderRadius.circular(BerrakRadius.box),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(BerrakRadius.box),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < group.items.length; i++)
                  MoveRow(
                    tx: group.items[i],
                    accountName: accountById[group.items[i].accountId]?.name,
                    divider: i < group.items.length - 1,
                    onTap: group.items[i].type == 'expense'
                        ? () => onTapExpense(group.items[i])
                        : null,
                    onDelete: () => onDelete(group.items[i]),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Hareketler ve Takvim ekranlarında kullanılan tek hareket satırı.
class MoveRow extends StatelessWidget {
  const MoveRow({
    super.key,
    required this.tx,
    required this.accountName,
    required this.divider,
    this.onTap,
    this.onDelete,
  });

  final Transaction tx;
  final String? accountName;
  final bool divider;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    final isIncome = tx.type == 'income';
    final isOutflow = tx.type == 'expense' || tx.type == 'interest';
    final signedKurus = isIncome
        ? tx.amountKurus
        : (isOutflow ? -tx.amountKurus : tx.amountKurus);
    final amountColor = isIncome
        ? tokens.income
        : (isOutflow ? tokens.text : tokens.muted);

    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: RowTile(
        leading: Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: tokens.raised,
            shape: BoxShape.circle,
          ),
          child: PhIcon(
            categoryIcon(tx.categoryId ?? ''),
            size: 18,
            color: tokens.muted,
          ),
        ),
        title: tx.description,
        subtitle: accountName,
        amount: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 132),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: MoneyText(
              signedKurus,
              size: 15,
              weight: FontWeight.w600,
              color: amountColor,
              showSign: isIncome || isOutflow,
            ),
          ),
        ),
        divider: divider,
        onTap: onTap,
      ),
    );

    if (onDelete == null) {
      return row;
    }

    return Dismissible(
      key: ValueKey(tx.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onDelete!(),
      background: Container(
        color: tokens.debt,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: const PhIcon(Ph.trash, size: 20, color: Colors.white),
      ),
      child: row,
    );
  }
}

class _ChooserOption<T> {
  const _ChooserOption({
    required this.value,
    required this.label,
    this.icon,
  });

  final T value;
  final String label;
  final IconData? icon;
}

class _ChooserResult<T> {
  const _ChooserResult(this.value);

  final T value;
}

Future<_ChooserResult<T>?> _showChooserSheet<T>(
  BuildContext context, {
  required String title,
  required List<_ChooserOption<T>> options,
  required T selectedValue,
}) {
  final tokens = context.berrak;
  return showModalBottomSheet<_ChooserResult<T>>(
    context: context,
    useRootNavigator: true,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: tokens.surf,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(BerrakRadius.box),
      ),
    ),
    sheetAnimationStyle: AnimationStyle(
      duration: BerrakMotion.of(context, BerrakMotion.sheet),
      curve: BerrakMotion.drawer,
    ),
    builder: (sheetContext) {
      final sheetTokens = sheetContext.berrak;
      final safeBottom = MediaQuery.paddingOf(sheetContext).bottom;
      return ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.7,
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 12, 20, safeBottom + 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: sheetTokens.line,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: sheetTokens.text,
                ),
              ),
              const SizedBox(height: 8),
              for (var i = 0; i < options.length; i++)
                RowTile(
                  leading: options[i].icon != null
                      ? PhIcon(
                          options[i].icon!,
                          size: 18,
                          color: options[i].value == selectedValue
                              ? sheetTokens.accent
                              : sheetTokens.muted,
                        )
                      : null,
                  title: options[i].label,
                  trailing: options[i].value == selectedValue
                      ? PhIcon(Ph.check, size: 18, color: sheetTokens.accent)
                      : null,
                  divider: i < options.length - 1,
                  onTap: () => Navigator.of(
                    sheetContext,
                  ).pop(_ChooserResult<T>(options[i].value)),
                ),
            ],
          ),
        ),
      );
    },
  );
}
