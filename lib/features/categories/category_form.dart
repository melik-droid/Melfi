import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../core/format/money.dart';
import '../../core/format/text.dart';
import '../../data/db/database.dart';
import '../../data/repos/categories_repo.dart';
import '../../data/sync/user_edits.dart';
import '../../design/design.dart';
import '../wallet/wallet_ui.dart';
import 'category_style.dart';
import '../../l10n/l10n.dart';

/// Adds a new category or edits an existing one.
///
/// With [onSaved], the saved category's id is passed back before the page pops
/// to the form that opened it.
SheetPage categoryFormPage({
  Category? category,
  String kind = 'expense',
  bool kindFixed = false,
  ValueChanged<String>? onSaved,
}) {
  String title(AppLocalizations l10n) => category != null
      ? category.name
      : kindFixed
      ? (kind == 'income' ? l10n.categoryNewIncome : l10n.categoryNewExpense)
      : l10n.categoriesNew;
  return SheetPage(
    titleOf: title,
    builder: (_) => _CategoryForm(
      category: category,
      kind: category?.kind ?? kind,
      kindFixed: kindFixed,
      onSaved: onSaved,
    ),
  );
}

class _CategoryForm extends ConsumerStatefulWidget {
  const _CategoryForm({
    required this.category,
    required this.kind,
    required this.kindFixed,
    required this.onSaved,
  });

  final Category? category;
  final String kind;
  final bool kindFixed;
  final ValueChanged<String>? onSaved;

  @override
  ConsumerState<_CategoryForm> createState() => _CategoryFormState();
}

class _CategoryFormState extends ConsumerState<_CategoryForm> {
  late String _kind = widget.kind;
  late final _name = TextEditingController(text: widget.category?.name ?? '');
  late int? _color = widget.category?.color;
  late String _icon = widget.category?.icon ?? 'ellipsis';
  late final List<String> _keywords = [...?widget.category?.keywords];
  final _kw = TextEditingController();
  // Read at the start: [dispose] must not touch ref.
  late final AppPrefs _prefs;
  late final TextEditingController _limit;

  String? _nameError;
  String? _limitError;
  bool _saving = false;

  bool get _isEdit => widget.category != null;
  bool get _isFallback => widget.category?.isFallback ?? false;

  @override
  void initState() {
    super.initState();
    _prefs = ref.read(prefsProvider);
    _limit = TextEditingController(
      text: amountPrefill(widget.category?.monthlyLimitKurus, _prefs),
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _kw.dispose();
    _limit.dispose();
    super.dispose();
  }

  void _addKeyword() {
    final k = trLower(_kw.text.trim());
    _kw.clear();
    if (k.isEmpty || _keywords.any((x) => trLower(x) == k)) return;
    setState(() => _keywords.add(k));
  }

  Future<void> _save() async {
    if (_saving) return;
    final existing = widget.category;
    final name = _isFallback ? existing!.name : _name.text.trim();
    final nameError = !_isFallback && name.isEmpty
        ? context.l10n.categoryNameRequired
        : null;
    // Income categories have no limit, whatever the hidden field holds.
    final (typed, typedOk) = _kind == 'expense'
        ? readAmount(
            _limit.text,
            blank: blankMeans(existing?.monthlyLimitKurus, _prefs, null),
          )
        : (null, true);
    final limitError = !typedOk
        ? context.l10n.errorAmountExample(moneyInput(125050, _prefs.numerals))
        : (typed ?? 0) < 0
        ? context.l10n.categoryLimitNegative
        : null;
    if (nameError != null || limitError != null) {
      Haptics.play(Haptic.error);
      setState(() {
        _nameError = nameError;
        _limitError = limitError;
      });
      return;
    }
    final limit = typed == 0 ? null : typed;

    setState(() {
      _saving = true;
      _nameError = null;
      _limitError = null;
    });

    final repo = ref.read(categoriesRepoProvider);
    final edits = ref.read(userEditsProvider);
    final toast = ref.read(toastProvider.notifier);
    final l10n = context.l10n;
    final sheet = SheetController.of(context);
    final keywords = List<String>.unmodifiable(_keywords);

    try {
      final String id;
      if (existing == null) {
        id = await repo.add(
          kind: _kind,
          name: name,
          icon: _icon,
          color: _color,
          keywords: keywords,
          monthlyLimitKurus: limit,
        );
        undoToast(toast, l10n.categoryAdded(name), () => repo.delete(id));
      } else {
        await edits.over(
          [existing],
          () => repo.update(
            existing.id,
            name: name,
            icon: _icon,
            color: _color,
            keywords: keywords,
            monthlyLimitKurus: limit,
          ),
        );
        id = existing.id;
        undoToast(
          toast,
          l10n.categorySaved(name),
          () => repo.restore(existing),
        );
      }
      if (mounted) {
        widget.onSaved?.call(id);
        sheet.pop();
      }
    } on DuplicateCategoryName {
      Haptics.play(Haptic.error);
      if (mounted) {
        setState(() {
          _saving = false;
          _nameError = l10n.categoryExists;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _saving = false);
      toast.show(l10n.saveFailed, haptic: Haptic.error);
    }
  }

  Future<void> _delete() async {
    if (_saving) return;
    final existing = widget.category;
    if (existing == null || existing.isFallback) return;

    setState(() => _saving = true);
    final repo = ref.read(categoriesRepoProvider);
    final edits = ref.read(userEditsProvider);
    final toast = ref.read(toastProvider.notifier);
    final l10n = context.l10n;
    final sheet = SheetController.of(context);

    try {
      final removal = await edits.over(
        [existing],
        () => repo.delete(existing.id),
        revive: false,
      );
      undoToast(
        toast,
        l10n.categoryDeleted(existing.name),
        () => repo.undoDelete(removal),
        haptic: Haptic.warning,
      );
      if (mounted) sheet.pop();
    } catch (_) {
      if (mounted) setState(() => _saving = false);
      toast.show(l10n.saveFailed, haptic: Haptic.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    final sectionStyle = text.bodyMedium!.copyWith(
      fontSize: 13,
      fontWeight: FontWeight.w600,
    );

    OutlineInputBorder fieldBorder(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.field),
          borderSide: BorderSide(color: color, width: width),
        );

    return SubmitOnEnter(
      onSubmit: _saving ? null : _save,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: CategoryIcon(icon: _icon, color: _color, size: 64),
          ),
          if (!_isEdit && !widget.kindFixed) ...[
            const SizedBox(height: 16),
            MSegmented<String>(
              semanticLabel: context.l10n.categoriesKind,
              segments: [
                MSegment('expense', context.l10n.kindExpense),
                MSegment('income', context.l10n.kindIncome),
              ],
              value: _kind,
              onChanged: (value) => setState(() {
                _kind = value;
                _nameError = null;
                _limitError = null;
              }),
            ),
          ],
          const SizedBox(height: 16),
          if (_isFallback) ...[
            Text(
              widget.category!.name,
              style: text.bodyLarge!.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              context.l10n.categoryFallbackNote,
              style: text.bodySmall!.copyWith(color: c.muted),
            ),
          ] else
            MTextField(
              label: context.l10n.categoryName,
              hint: context.l10n.categoryNameHint,
              controller: _name,
              maxLength: 40,
              errorText: _nameError,
              onChanged: (_) {
                if (_nameError != null) setState(() => _nameError = null);
              },
            ),
          if (_kind == 'expense') ...[
            const SizedBox(height: 16),
            MTextField(
              label: context.l10n.categoryLimitLabel,
              hint: amountHint(
                widget.category?.monthlyLimitKurus,
                _prefs,
                context.l10n.categoryNoLimit,
              ),
              controller: _limit,
              keyboardType: const TextInputType.numberWithOptions(
                signed: true,
                decimal: true,
              ),
              errorText: _limitError,
              onChanged: (_) {
                if (_limitError != null) setState(() => _limitError = null);
              },
            ),
          ],
          const SizedBox(height: 16),
          Text(context.l10n.categoryColor, style: sectionStyle),
          const SizedBox(height: 8),
          Semantics(
            container: true,
            explicitChildNodes: true,
            label: context.l10n.categoryColor,
            child: Wrap(
              runSpacing: 4,
              children: [
                for (final (index, color) in categoryColors.indexed)
                  _ColorDot(
                    color: color,
                    label: categoryColorLabel(context.l10n, index),
                    selected: _color == color,
                    onTap: () {
                      if (color != _color) Haptics.play(Haptic.select);
                      setState(() => _color = color);
                    },
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(context.l10n.categoryIcon, style: sectionStyle),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final name in categoryIconNames)
                MergeSemantics(
                  child: Semantics(
                    selected: _icon == name,
                    child: Pressable(
                      semanticLabel: categoryIconLabel(context.l10n, name),
                      borderRadius: BorderRadius.circular(44 * 0.32),
                      onTap: () {
                        if (name != _icon) Haptics.play(Haptic.select);
                        setState(() => _icon = name);
                      },
                      child: CategoryIcon(
                        icon: name,
                        color: _color,
                        selected: _icon == name,
                        size: 44,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text(context.l10n.categoryKeywords, style: sectionStyle),
          if (_keywords.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final keyword in _keywords)
                  _KeywordChip(
                    keyword: keyword,
                    onRemove: () => setState(() => _keywords.remove(keyword)),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          ExcludeSemantics(
            child: Text(
              context.l10n.categoryNewKeyword,
              style: text.bodySmall!.copyWith(color: c.muted),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                // Enter adds the word here instead of saving the category.
                child: SubmitOnEnter(
                  claimsFocus: false,
                  onSubmit: _addKeyword,
                  child: Semantics(
                    label: context.l10n.categoryNewKeyword,
                    child: TextField(
                      controller: _kw,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _addKeyword(),
                      style: text.bodyLarge,
                      decoration: InputDecoration(
                        hintText: context.l10n.categoryKeywordHint,
                        hintStyle: text.bodyLarge!.copyWith(color: c.muted),
                        filled: true,
                        fillColor: c.card,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 14,
                        ),
                        enabledBorder: fieldBorder(c.line),
                        focusedBorder: fieldBorder(c.accent, 2),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              MButton(
                label: context.l10n.categoryKeywordAdd,
                kind: MButtonKind.outline,
                expand: false,
                onPressed: _addKeyword,
              ),
            ],
          ),
          const SizedBox(height: 16),
          MButton(
            label: context.l10n.actionSave,
            onPressed: _saving ? null : _save,
          ),
          if (_isEdit && !_isFallback) ...[
            const SizedBox(height: 10),
            MButton(
              label: context.l10n.categoryDelete,
              kind: MButtonKind.danger,
              onPressed: _saving ? null : _delete,
            ),
          ],
        ],
      ),
    );
  }
}

class _ColorDot extends StatelessWidget {
  const _ColorDot({
    required this.color,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final int? color;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return MergeSemantics(
      child: Semantics(
        selected: selected,
        child: Pressable(
          semanticLabel: label,
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          haptic: selected ? null : Haptic.select,
          child: SizedBox.square(
            dimension: 44,
            child: Center(
              child: Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: selected
                    ? BoxDecoration(
                        shape: BoxShape.circle,
                        color: c.bg,
                        border: Border.all(color: c.accent, width: 2),
                      )
                    : null,
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: categoryTint(color, context),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _KeywordChip extends StatelessWidget {
  const _KeywordChip({required this.keyword, required this.onRemove});

  final String keyword;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;

    return Pressable(
      semanticLabel: context.l10n.categoryRemoveKeyword(keyword),
      borderRadius: BorderRadius.circular(999),
      onTap: onRemove,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
        child: Center(
          widthFactor: 1,
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 6, 10, 6),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: c.line),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    keyword,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodyMedium!.copyWith(fontSize: 13),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '✕',
                  style: text.bodyMedium!.copyWith(
                    fontSize: 13,
                    color: c.muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
