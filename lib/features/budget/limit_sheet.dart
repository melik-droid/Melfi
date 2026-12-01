import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../data/db/database.dart';
import '../../data/repos/categories_repo.dart';
import '../../design/design.dart';
import '../../domain/budget.dart';
import '../../domain/year_month.dart';
import '../categories/category_style.dart';
import '../ledger/entry_parts.dart';
import '../ledger/ledger_model.dart';
import '../payments/amount_parts.dart';
import '../wallet/wallet_ui.dart';
import 'budget_model.dart';

/// One press of a step button: ₺500.
const _stepKurus = 50000;

/// The monthly limit of a category, beside what it took in [month].
SheetPage limitPage(String categoryId, YearMonth month) => SheetPage(
  title: 'Bütçe sınırı',
  header: (_) => _CategoryName(categoryId),
  padded: false,
  builder: (_) => _Limit(categoryId, month),
);

/// The expense categories still without a limit; a row opens its limit.
SheetPage newLimitPage(YearMonth month) =>
    SheetPage(title: 'Sınır ekle', builder: (_) => _NewLimit(month));

class _CategoryName extends ConsumerWidget {
  const _CategoryName(this.id);

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesProvider).value ?? const [];
    return Text(
      categories.where((c) => c.id == id).firstOrNull?.name ?? '',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.titleLarge!
          .copyWith(fontSize: 18, fontWeight: FontWeight.w600),
    );
  }
}

class _Limit extends ConsumerStatefulWidget {
  const _Limit(this.categoryId, this.month);

  final String categoryId;
  final YearMonth month;

  @override
  ConsumerState<_Limit> createState() => _LimitState();
}

class _LimitState extends ConsumerState<_Limit> {
  TypedAmount? _amount;

  /// The saved limit [_amount] started from, and whether the user changed it.
  int? _start;
  bool _edited = false;
  bool _saving = false;

  /// The category as it was when saving began: the sheet must not change while
  /// it leaves.
  Category? _held;

  /// Saves [kurus]; null removes the limit.
  Future<void> _change(Category category, int? kurus) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _held = category;
    });
    final repo = ref.read(categoriesRepoProvider);
    final toast = ref.read(toastProvider.notifier);
    final sheet = SheetController.of(context);
    try {
      await repo.setLimit(category.id, kurus);
      undoToast(
        toast,
        '${category.name} sınırı '
        '${kurus == null ? 'kaldırıldı' : 'kaydedildi'}',
        () => repo.restore(category),
        haptic: kurus == null ? Haptic.warning : Haptic.success,
      );
      if (mounted) sheet.close();
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _held = null;
        });
      }
      failedToast(toast);
    }
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(prefsProvider);
    final categories = ref.watch(categoriesProvider).value;
    final spent = ref.watch(spentProvider(widget.month)).value;
    final category =
        _held ??
        categories?.where((c) => c.id == widget.categoryId).firstOrNull;
    if (category == null || spent == null) return const SizedBox.shrink();

    final saved = category.monthlyLimitKurus;
    // An untouched figure follows the saved limit, so an undo shows here too.
    if (_amount == null || (!_edited && saved != _start)) {
      _start = saved;
      _amount = TypedAmount(saved);
    }
    final typed = _amount!;
    final limit = typed.kurus;
    final taken = spent[category.id] ?? 0;
    final state = budgetState(taken, limit, prefs.budgetWarn);
    final c = context.colors;
    const side = EdgeInsets.symmetric(horizontal: 20);

    void press(String key) => setState(() {
      _edited = true;
      typed.press(key, hidden: prefs.hideAmounts);
    });
    void step(int by) => setState(() {
      _edited = true;
      typed.set(limit + by);
    });

    return SubmitOnEnter(
      onSubmit: !_saving && limit > 0 ? () => _change(category, limit) : null,
      child: KeypadFocus(
        onKey: press,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: side,
              child: Text(
                '${widget.month.title}: ${prefs.money(taken)} harcandı',
                textAlign: TextAlign.center,
                style: walletText(context, 13, color: c.muted),
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: side,
              child: Row(
                children: [
                  _Step(
                    icon: Lu.minus,
                    label: '500 azalt',
                    onTap: limit > _stepKurus ? () => step(-_stepKurus) : null,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AmountDisplay(
                          text: typed.display(hidden: prefs.hideAmounts),
                          empty: typed.isEmpty,
                          size: 44,
                          height: 58,
                        ),
                        Text(
                          'aylık sınır',
                          style: walletText(context, 12, color: c.muted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _Step(
                    icon: Lu.plus,
                    label: '500 artır',
                    onTap: () => step(_stepKurus),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: side,
              child: ShareBar(
                key: const Key('limitBar'),
                share: limit > 0 ? taken / limit : 0,
                color: budgetBar(state, c),
              ),
            ),
            Padding(
              padding: side.copyWith(top: 8),
              // Nothing is left or over while there is no limit to compare with.
              child: Text(
                limit > 0 ? budgetLeftText(prefs, limit - taken) : '',
                style: walletText(context, 13, color: budgetInk(state, c)),
              ),
            ),
            Keypad(onKey: press, keyHeight: 46),
            Padding(
              padding: side,
              child: MButton(
                label: 'Kaydet',
                onPressed: !_saving && limit > 0
                    ? () => _change(category, limit)
                    : null,
              ),
            ),
            if (saved != null)
              Padding(
                padding: side.copyWith(top: 8),
                child: MButton(
                  label: 'Sınırı kaldır',
                  kind: MButtonKind.danger,
                  onPressed: _saving ? null : () => _change(category, null),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A round button that moves the limit by one step.
class _Step extends StatelessWidget {
  const _Step({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Opacity(
      opacity: onTap == null ? 0.45 : 1,
      child: Pressable(
        semanticLabel: label,
        borderRadius: BorderRadius.circular(999),
        haptic: Haptic.key,
        onTap: onTap,
        child: Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: c.card,
            shape: BoxShape.circle,
            border: Border.all(color: c.line),
          ),
          child: Icon(icon, size: 22, color: c.text),
        ),
      ),
    );
  }
}

class _NewLimit extends ConsumerWidget {
  const _NewLimit(this.month);

  final YearMonth month;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(prefsProvider);
    final categories = ref.watch(categoriesProvider).value;
    final spent = ref.watch(spentProvider(month)).value;
    if (categories == null || spent == null) return const SizedBox.shrink();
    final open = categories.where(lacksLimit).toList();
    final c = context.colors;

    return MCard(
      padding: EdgeInsets.zero,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, category) in open.indexed) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: c.line),
            Pressable(
              insetRing: true,
              onTap: () =>
                  SheetController.of(context)
                      .push(limitPage(category.id, month)),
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
                            style: walletText(
                              context,
                              15,
                              weight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${prefs.money(spent[category.id] ?? 0)} harcandı',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: walletText(context, 12, color: c.muted),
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
          ],
        ],
      ),
    );
  }
}
