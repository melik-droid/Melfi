import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/database/app_database.dart';
import '../../core/database/database_provider.dart';
import '../../design/design.dart';
import '../expense/category_icons.dart';
import 'logic/category_guess.dart';

final reviewInboxProvider = StreamProvider<List<Transaction>>((ref) {
  return ref.watch(databaseProvider).watchReviewInbox();
});

/// Berrak İncelenecekler ekranı (`/money/inbox`).
class InboxScreen extends ConsumerStatefulWidget {
  const InboxScreen({super.key});

  @override
  ConsumerState<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends ConsumerState<InboxScreen> {
  final Map<String, String> _selectedOverrides = <String, String>{};
  final Map<String, bool> _ruleToggles = <String, bool>{};
  final Set<String> _confirmingIds = <String>{};

  void _showRuleAddedToast() {
    final tokens = context.berrak;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    final isWide = MediaQuery.sizeOf(context).width >= BerrakBreakpoints.wide;
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        width: isWide ? 400 : null,
        duration: const Duration(seconds: 4),
        backgroundColor: tokens.text,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(BerrakRadius.button),
        ),
        content: Text('Kural eklendi', style: TextStyle(color: tokens.bg)),
      ),
    );
  }

  Future<void> _confirm({
    required Transaction tx,
    required String categoryId,
    required bool createRule,
    required String pattern,
  }) async {
    if (_confirmingIds.contains(tx.id)) return;
    setState(() => _confirmingIds.add(tx.id));
    try {
      final db = ref.read(databaseProvider);
      if (createRule && pattern.isNotEmpty) {
        await db.createMerchantRule(
          pattern: pattern,
          categoryId: categoryId,
        );
        if (mounted) {
          _showRuleAddedToast();
        }
      }
      await db.confirmReview(tx.id, categoryId: categoryId);
      if (mounted) {
        setState(() {
          _selectedOverrides.remove(tx.id);
          _ruleToggles.remove(tx.id);
        });
      }
    } finally {
      if (mounted) {
        setState(() => _confirmingIds.remove(tx.id));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    final isWide = MediaQuery.sizeOf(context).width >= BerrakBreakpoints.wide;
    final bottomPadding = MediaQuery.paddingOf(context).bottom + 96;

    final inboxAsync = ref.watch(reviewInboxProvider);
    final rules =
        ref.watch(merchantRulesProvider).value ?? const <MerchantRule>[];
    final categories =
        ref.watch(categoriesStreamProvider).value ?? const <Category>[];
    final accounts =
        ref.watch(accountsStreamProvider).value ?? const <Account>[];

    final accountById = {for (final a in accounts) a.id: a};
    final expenseCategories = [
      for (final c in categories)
        if (c.kind == 'expense' && c.deletedAt == null) c,
    ];
    final incomeCategories = [
      for (final c in categories)
        if (c.kind == 'income' && c.deletedAt == null) c,
    ];

    final items = inboxAsync.value ?? const <Transaction>[];

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Pressable(
              semanticLabel: 'Geri',
              onTap: () {
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go('/money/moves');
                }
              },
              child: const Padding(
                padding: EdgeInsets.all(4),
                child: PhIcon(Ph.caretLeft, size: 22),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'İncelenecekler',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: tokens.text,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        if (inboxAsync.isLoading && items.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (items.isEmpty)
          SurfaceBox(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            child: Text(
              'İncelenecek hareket yok.',
              style: TextStyle(fontSize: 14, color: tokens.muted),
            ),
          )
        else
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(height: 16),
            _buildItemCard(
              tx: items[i],
              rules: rules,
              categories: items[i].type == 'income'
                  ? incomeCategories
                  : expenseCategories,
              accountName: accountById[items[i].accountId]?.name,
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

  Widget _buildItemCard({
    required Transaction tx,
    required List<MerchantRule> rules,
    required List<Category> categories,
    required String? accountName,
  }) {
    final guessedId = guessCategory(
      tx.description,
      rules,
      importerSuggestion: tx.categoryId,
    );
    final selectedId = _selectedOverrides[tx.id] ?? guessedId;
    final pattern = suggestRulePattern(tx.description);
    final changedFromGuess =
        selectedId != null && selectedId != guessedId && pattern.isNotEmpty;
    final ruleOn = _ruleToggles[tx.id] ?? false;

    Category? selectedCategory;
    if (selectedId != null) {
      for (final c in categories) {
        if (c.id == selectedId) {
          selectedCategory = c;
          break;
        }
      }
    }

    return _InboxItemCard(
      key: ValueKey(tx.id),
      tx: tx,
      accountName: accountName,
      categories: categories,
      selectedCategoryId: selectedId,
      selectedCategoryName: selectedCategory?.name,
      showRuleToggle: changedFromGuess && selectedCategory != null,
      rulePattern: pattern,
      ruleEnabled: ruleOn,
      confirming: _confirmingIds.contains(tx.id),
      onSelectCategory: (catId) {
        setState(() {
          if (catId == guessedId) {
            _selectedOverrides.remove(tx.id);
            _ruleToggles.remove(tx.id);
          } else {
            _selectedOverrides[tx.id] = catId;
          }
        });
      },
      onToggleRule: (value) {
        setState(() => _ruleToggles[tx.id] = value);
      },
      onConfirm: selectedId == null
          ? null
          : () => _confirm(
              tx: tx,
              categoryId: selectedId,
              createRule: changedFromGuess && ruleOn,
              pattern: pattern,
            ),
    );
  }
}

class _InboxItemCard extends StatelessWidget {
  const _InboxItemCard({
    super.key,
    required this.tx,
    required this.accountName,
    required this.categories,
    required this.selectedCategoryId,
    required this.selectedCategoryName,
    required this.showRuleToggle,
    required this.rulePattern,
    required this.ruleEnabled,
    required this.confirming,
    required this.onSelectCategory,
    required this.onToggleRule,
    required this.onConfirm,
  });

  final Transaction tx;
  final String? accountName;
  final List<Category> categories;
  final String? selectedCategoryId;
  final String? selectedCategoryName;
  final bool showRuleToggle;
  final String rulePattern;
  final bool ruleEnabled;
  final bool confirming;
  final ValueChanged<String> onSelectCategory;
  final ValueChanged<bool> onToggleRule;
  final VoidCallback? onConfirm;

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
    final dateText = DateFormat('d MMM y', 'tr_TR').format(tx.occurredAt);
    final subtitle = accountName != null && accountName!.isNotEmpty
        ? '$dateText · $accountName'
        : dateText;

    return SurfaceBox(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tx.description,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: tokens.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 13, color: tokens.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              ConstrainedBox(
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
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final cat in categories)
                _CategoryChip(
                  label: cat.name,
                  icon: categoryIcon(cat.id),
                  selected: selectedCategoryId == cat.id,
                  onTap: () => onSelectCategory(cat.id),
                ),
            ],
          ),
          if (showRuleToggle && selectedCategoryName != null) ...[
            const SizedBox(height: 14),
            Divider(height: 1, thickness: 1, color: tokens.line),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Hep böyle olsun · $rulePattern → $selectedCategoryName',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: tokens.text,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Switch(
                  key: const Key('ruleToggle'),
                  value: ruleEnabled,
                  onChanged: onToggleRule,
                  activeThumbColor: tokens.accent,
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            height: 44,
            child: FilledButton(
              onPressed: confirming ? null : onConfirm,
              style: FilledButton.styleFrom(
                backgroundColor: tokens.accent,
                foregroundColor: tokens.onAccent,
                disabledBackgroundColor: tokens.raised,
                disabledForegroundColor: tokens.muted,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(BerrakRadius.button),
                ),
                textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: const Text('Onayla'),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    final bgColor = selected ? tokens.accentSoft : tokens.raised;
    final fgColor = selected ? tokens.accent : tokens.text;
    final iconColor = selected ? tokens.accent : tokens.muted;
    final borderColor = selected
        ? tokens.accent.withValues(alpha: 0.25)
        : Colors.transparent;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Pressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(BerrakRadius.chip),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              PhIcon(icon, size: 15, color: iconColor),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: fgColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
