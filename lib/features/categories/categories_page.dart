import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../data/db/database.dart';
import '../../design/design.dart';
import '../ledger/ledger_model.dart';
import 'category_form.dart';
import 'category_style.dart';
import '../../l10n/l10n.dart';

/// Lists expense and income categories with their recognition keywords.
SheetPage categoriesPage() => SheetPage(
  titleOf: (l10n) => l10n.categoriesTitle,
  builder: (_) => const _Categories(),
);

class _Categories extends ConsumerStatefulWidget {
  const _Categories();

  @override
  ConsumerState<_Categories> createState() => _CategoriesState();
}

class _CategoriesState extends ConsumerState<_Categories> {
  String _kind = 'expense';

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    final all = ref.watch(categoriesProvider).value ?? const <Category>[];
    final prefs = ref.watch(prefsProvider);
    final items = [
      for (final cat in all)
        if (cat.kind == _kind) cat,
    ];
    final sheet = SheetController.of(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MSegmented<String>(
          semanticLabel: context.l10n.categoriesKind,
          segments: [
            MSegment('expense', context.l10n.kindExpense),
            MSegment('income', context.l10n.kindIncome),
          ],
          value: _kind,
          onChanged: (value) => setState(() => _kind = value),
        ),
        const SizedBox(height: 12),
        Text(
          context.l10n.categoriesHint,
          style: text.bodySmall!.copyWith(color: c.muted),
        ),
        if (items.isNotEmpty) ...[
          const SizedBox(height: 12),
          MCard(
            padding: EdgeInsets.zero,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (i, cat) in items.indexed) ...[
                  if (i > 0) Divider(height: 1, thickness: 1, color: c.line),
                  _CategoryRow(
                    category: cat,
                    prefs: prefs,
                    onTap: () => sheet.push(categoryFormPage(category: cat)),
                  ),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        MButton(
          label: context.l10n.categoriesNew,
          kind: MButtonKind.outline,
          icon: Lu.plus,
          onPressed: () => sheet.push(categoryFormPage(kind: _kind)),
        ),
      ],
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    required this.category,
    required this.prefs,
    required this.onTap,
  });

  final Category category;
  final AppPrefs prefs;
  final VoidCallback onTap;

  static String _keywordsSub(AppLocalizations l10n, List<String> keywords) {
    if (keywords.isEmpty) return l10n.categoriesNoKeywords;
    final head = keywords.take(3).join(', ');
    return keywords.length > 3 ? '$head…' : head;
  }

  /// `₺8.000 sınır · migros…`, or only the keywords.
  String _sub(AppLocalizations l10n) {
    final words = _keywordsSub(l10n, category.keywords);
    final limit = category.monthlyLimitKurus;
    if (category.kind != 'expense' || limit == null) return words;
    return l10n.categoriesLimitSub(prefs.money(limit), words);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;

    return Pressable(
      onTap: onTap,
      insetRing: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
          child: Row(
            children: [
              CategoryIcon(
                icon: category.icon,
                color: category.color,
                size: 38,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      category.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodyMedium!.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _sub(context.l10n),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall!.copyWith(color: c.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Lu.chevronRight, size: 18, color: c.muted),
            ],
          ),
        ),
      ),
    );
  }
}
