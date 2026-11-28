import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/utils/money.dart';
import '../../../design/design.dart';
import '../../expense/category_icons.dart';
import '../../home/home_providers.dart';
import '../money_providers.dart';

/// Yaşam giderleri section showing budgeted expense categories,
/// spend/limit bars, optional YoY + inflation comparison, and a Bütçe ekle flow.
class LivingSection extends ConsumerWidget {
  const LivingSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.berrak;
    final rows = ref.watch(livingBudgetRowsProvider);
    final inflationRate = ref.watch(inflationRateProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          'Yaşam giderleri',
          trailing: Pressable(
            onTap: () => _showBudgetModal(context),
            semanticLabel: 'Bütçe ekle',
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Text(
                'Bütçe ekle',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: tokens.accent,
                ),
              ),
            ),
          ),
        ),
        SurfaceBox(
          child: rows.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'Henüz bütçe yok.',
                    style: TextStyle(fontSize: 14, color: tokens.muted),
                  ),
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < rows.length; i++)
                      _LivingBudgetTile(
                        row: rows[i],
                        inflationRate: inflationRate,
                        divider: i < rows.length - 1,
                        onTap: () => _showBudgetModal(
                          context,
                          initialCategoryId: rows[i].category.id,
                          initialLimitKurus: rows[i].budget.limitKurus,
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _LivingBudgetTile extends StatelessWidget {
  const _LivingBudgetTile({
    required this.row,
    required this.inflationRate,
    required this.divider,
    required this.onTap,
  });

  final LivingBudgetRow row;
  final double? inflationRate;
  final bool divider;
  final VoidCallback onTap;

  String? _comparisonSubtitle() {
    if (row.lastYearSpentKurus <= 0) return null;
    final deltaPct =
        (((row.spentKurus - row.lastYearSpentKurus) / row.lastYearSpentKurus) *
                100)
            .round();
    final sign = deltaPct >= 0 ? '+' : '-';
    final base = 'Geçen yıl $sign%${deltaPct.abs()}';
    if (inflationRate == null) return base;
    final infPct = (inflationRate! * 100).round();
    return '$base · enflasyon %$infPct';
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    final limit = row.budget.limitKurus;
    final spent = row.spentKurus;
    final isOver = spent > limit;
    final ratio = limit > 0 ? (spent / limit).clamp(0.0, 1.0) : 0.0;
    final barColor = isOver ? tokens.debt : tokens.accent;
    final parts = <(double, Color)>[
      if (ratio > 0) (ratio, barColor),
      if (ratio < 1.0) (1.0 - ratio, tokens.line),
    ];
    final subtitle = _comparisonSubtitle();

    final content = Pressable(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    row.category.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: tokens.text,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      '${MoneyUtils.formatKurus(spent)} / ${MoneyUtils.formatKurus(limit)}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: isOver ? tokens.debt : tokens.muted,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            BerrakBar(parts, height: 6),
            if (subtitle != null) ...[
              const SizedBox(height: 6),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 12,
                  color: tokens.muted,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ],
        ),
      ),
    );

    if (!divider) return content;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        content,
        Divider(height: 1, thickness: 1, color: tokens.line),
      ],
    );
  }
}

Future<void> _showBudgetModal(
  BuildContext context, {
  String? initialCategoryId,
  int? initialLimitKurus,
}) {
  final isWide = MediaQuery.sizeOf(context).width >= BerrakBreakpoints.wide;
  if (isWide) {
    return showGeneralDialog<void>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: true,
      barrierLabel: 'Kapat',
      barrierColor: Colors.black.withValues(alpha: 0.32),
      transitionDuration: Duration.zero,
      pageBuilder: (dialogContext, _, _) {
        final tokens = dialogContext.berrak;
        return Dialog(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: SurfaceBox(
              padding: const EdgeInsets.all(24),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Bütçe ekle',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: tokens.text,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Pressable(
                          onTap: () => Navigator.of(dialogContext).pop(),
                          semanticLabel: 'Kapat',
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: tokens.raised,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: KeyLabel(
                              'esc',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: tokens.muted,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _BudgetFormBody(
                      initialCategoryId: initialCategoryId,
                      initialLimitKurus: initialLimitKurus,
                      onSaved: () => Navigator.of(dialogContext).pop(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  final tokens = context.berrak;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    useSafeArea: true,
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
      final viewInsetBottom = MediaQuery.viewInsetsOf(sheetContext).bottom;
      final safeBottom = MediaQuery.paddingOf(sheetContext).bottom;
      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          viewInsetBottom + safeBottom + 20,
        ),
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
              'Bütçe ekle',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: sheetTokens.text,
              ),
            ),
            const SizedBox(height: 16),
            _BudgetFormBody(
              initialCategoryId: initialCategoryId,
              initialLimitKurus: initialLimitKurus,
              onSaved: () => Navigator.of(sheetContext).pop(),
            ),
          ],
        ),
      );
    },
  );
}

class _BudgetFormBody extends ConsumerStatefulWidget {
  const _BudgetFormBody({
    required this.initialCategoryId,
    required this.initialLimitKurus,
    required this.onSaved,
  });

  final String? initialCategoryId;
  final int? initialLimitKurus;
  final VoidCallback onSaved;

  @override
  ConsumerState<_BudgetFormBody> createState() => _BudgetFormBodyState();
}

class _BudgetFormBodyState extends ConsumerState<_BudgetFormBody> {
  final TextEditingController _amountController = TextEditingController();
  String? _selectedCategoryId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selectedCategoryId = widget.initialCategoryId;
    final initial = widget.initialLimitKurus;
    if (initial != null && initial > 0) {
      final whole = initial ~/ 100;
      final frac = initial % 100;
      _amountController.text = frac == 0
          ? '$whole'
          : '$whole,${frac.toString().padLeft(2, '0')}';
    }
    _amountController.addListener(_rebuild);
  }

  @override
  void dispose() {
    _amountController
      ..removeListener(_rebuild)
      ..dispose();
    super.dispose();
  }

  void _rebuild() => setState(() {});

  int? get _parsedAmountKurus =>
      MoneyUtils.parseToKurus(_amountController.text);

  Future<void> _submit(Category? selectedCategory) async {
    if (_saving || selectedCategory == null) return;
    final amountKurus = _parsedAmountKurus;
    if (amountKurus == null || amountKurus <= 0) return;

    setState(() => _saving = true);
    try {
      final month = ref.read(selectedMonthProvider);
      final yearMonth =
          '${month.year.toString().padLeft(4, '0')}-${month.month.toString().padLeft(2, '0')}';
      await ref.read(databaseProvider).upsertBudget(
            categoryId: selectedCategory.id,
            yearMonth: yearMonth,
            limitKurus: amountKurus,
          );
      widget.onSaved();
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    final categories =
        ref.watch(categoriesStreamProvider).value ?? const <Category>[];
    final expenseCategories = categories
        .where((c) => c.kind == 'expense' && c.deletedAt == null)
        .toList(growable: false);

    Category? activeCategory;
    if (expenseCategories.isNotEmpty) {
      if (_selectedCategoryId != null) {
        for (final c in expenseCategories) {
          if (c.id == _selectedCategoryId) {
            activeCategory = c;
            break;
          }
        }
      }
      activeCategory ??= expenseCategories.first;
    }

    final amountKurus = _parsedAmountKurus;
    final canSave =
        !_saving &&
        activeCategory != null &&
        amountKurus != null &&
        amountKurus > 0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final cat in expenseCategories)
              Pressable(
                onTap: () => setState(() => _selectedCategoryId = cat.id),
                semanticLabel: cat.name,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: activeCategory?.id == cat.id
                        ? tokens.accentSoft
                        : tokens.raised,
                    borderRadius: BorderRadius.circular(BerrakRadius.chip),
                    border: Border.all(
                      color: activeCategory?.id == cat.id
                          ? tokens.accent.withValues(alpha: 0.25)
                          : Colors.transparent,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      PhIcon(
                        categoryIcon(cat.id),
                        size: 15,
                        color: activeCategory?.id == cat.id
                            ? tokens.accent
                            : tokens.muted,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          cat.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: activeCategory?.id == cat.id
                                ? FontWeight.w600
                                : FontWeight.w500,
                            color: activeCategory?.id == cat.id
                                ? tokens.accent
                                : tokens.text,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          'Tutar',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: tokens.muted,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          key: const Key('budgetAmountField'),
          controller: _amountController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            prefixText: '₺ ',
            prefixStyle: TextStyle(color: tokens.muted, fontSize: 16),
            hintText: '0,00',
          ),
          style: const TextStyle(
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 20),
        SizedBox(
          height: 52,
          width: double.infinity,
          child: FilledButton(
            key: const Key('saveBudget'),
            onPressed: canSave ? () => _submit(activeCategory) : null,
            style: FilledButton.styleFrom(
              backgroundColor: tokens.accent,
              foregroundColor: tokens.onAccent,
              disabledBackgroundColor: tokens.raised,
              disabledForegroundColor: tokens.muted,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(BerrakRadius.button),
              ),
              textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            child: const Text('Kaydet'),
          ),
        ),
      ],
    );
  }
}
