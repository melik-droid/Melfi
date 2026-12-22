import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../core/format/money.dart';
import '../../data/repos/cards_repo.dart';
import '../../data/sync/user_edits.dart';
import '../../design/design.dart';
import 'card_face.dart';
import 'day_grid.dart';
import 'wallet_model.dart';
import 'wallet_ui.dart';
import '../../l10n/l10n.dart';

const _amountKeys = TextInputType.numberWithOptions(
  signed: true,
  decimal: true,
);

/// Adding a card, or editing [card].
SheetPage cardFormPage({CardView? card}) => SheetPage(
  titleOf: (l10n) => card == null ? l10n.cardNew : l10n.cardEdit,
  builder: (_) => _CardForm(card),
);

enum _DayField { cut, due }

enum _Typed { debt, left }

/// A card's total debt, typed as the debt or as the limit that is left. Typing
/// in one fills the other, except while amounts are hidden.
class _DebtInput {
  _DebtInput({required this.limit, required this.hidden, String debt = ''})
    : debt = TextEditingController(text: debt) {
    _debtText = this.debt.text;
    this.debt.addListener(() => _changed(_Typed.debt));
    left.addListener(() => _changed(_Typed.left));
  }

  /// The card's limit now, null while it is not a valid amount.
  final int? Function() limit;
  final bool hidden;
  final TextEditingController debt;
  final left = TextEditingController();

  _Typed? _source;
  String _debtText = '';
  String _leftText = '';
  bool _mirroring = false;

  /// Whether the limit that is left is what was typed last.
  bool get typedLeft => _source == _Typed.left && left.text.trim().isNotEmpty;

  void dispose() {
    debt.dispose();
    left.dispose();
  }

  // Controllers also notify on a moved cursor: only a new text counts.
  void _changed(_Typed which) {
    if (_mirroring) return;
    final field = which == _Typed.debt ? debt : left;
    final before = which == _Typed.debt ? _debtText : _leftText;
    if (field.text == before) return;
    if (which == _Typed.debt) {
      _debtText = field.text;
    } else {
      _leftText = field.text;
    }
    _source = which;
    _mirror();
  }

  /// The limit was edited: the field that was not typed in follows it.
  void limitChanged() {
    if (_source != null) _mirror();
  }

  void _mirror() {
    final limit = this.limit();
    if (hidden || limit == null) return;
    _mirroring = true;
    final typed = _source == _Typed.debt ? debt : left;
    final other = _source == _Typed.debt ? left : debt;
    final kurus = typed.text.trim().isEmpty
        ? null
        : parseMoney(typed.text.trim());
    other.text = kurus == null ? '' : moneyInput(limit - kurus);
    if (_source == _Typed.debt) {
      _leftText = other.text;
    } else {
      _debtText = other.text;
    }
    _mirroring = false;
  }

  /// The total debt typed as `(value, ok)`; [blank] when nothing was typed.
  (int?, bool) read({required int? limit, required int? blank}) {
    if (typedLeft) {
      final (left, ok) = readAmount(this.left.text);
      if (!ok || left == null) return (null, false);
      // Without a valid limit the limit field shows the error.
      return (limit == null ? 0 : limit - left, true);
    }
    return readAmount(debt.text, blank: blank);
  }
}

class _CardForm extends ConsumerStatefulWidget {
  const _CardForm(this.card);

  final CardView? card;

  @override
  ConsumerState<_CardForm> createState() => _CardFormState();
}

class _CardFormState extends ConsumerState<_CardForm> {
  CardView? get _editing => widget.card;

  late final _bank = TextEditingController(text: _editing?.card.bankName);
  late final _name = TextEditingController(text: _editing?.card.name);
  late final _last4 = TextEditingController(text: _editing?.card.last4);
  // Read in initState: controllers may first be touched in dispose.
  late final AppPrefs _prefs;
  late final _limit = TextEditingController(
    text: amountPrefill(_editing?.card.limitKurus, _prefs),
  );
  late final _input = _DebtInput(
    limit: () => parseMoney(_limit.text.trim()),
    hidden: _prefs.hideAmounts,
  );

  late int _theme = _editing?.card.theme ?? 0;

  /// A new card starts on the first pattern; an edited one shows its own.
  late int _pattern = _editing?.art ?? 0;
  late int? _cut = _editing?.card.statementDay;
  late int? _due = _editing?.card.dueDay;
  _DayField _active = _DayField.cut;

  String? _bankError, _nameError, _last4Error, _limitError, _debtError;
  String? _daysError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _prefs = ref.read(prefsProvider);
    for (final c in [_bank, _name, _limit, _input.debt, _input.left, _last4]) {
      c.addListener(_redraw);
    }
    _limit.addListener(_input.limitChanged);
  }

  void _redraw() => setState(() {});

  @override
  void dispose() {
    for (final c in [_bank, _name, _last4, _limit]) {
      c.dispose();
    }
    _input.dispose();
    super.dispose();
  }

  void _pickDay(int day) => setState(() {
    if (_active == _DayField.cut) {
      _cut = day;
      _active = _DayField.due;
    } else {
      _due = day;
    }
    _daysError = null;
  });

  Future<void> _save() async {
    if (_saving) return;
    final bank = _bank.text.trim();
    final name = _name.text.trim();
    final last4 = _last4.text.trim();
    final (limit, limitOk) = readAmount(
      _limit.text,
      blank: blankMeans(_editing?.card.limitKurus, _prefs, null),
    );
    final (debt, debtOk) = _input.read(limit: limit, blank: 0);
    setState(() {
      _bankError = bank.isEmpty ? context.l10n.errorBank : null;
      _nameError = name.isEmpty ? context.l10n.errorCardName : null;
      _last4Error = last4.isEmpty || RegExp(r'^\d{4}$').hasMatch(last4)
          ? null
          : context.l10n.errorLast4;
      _limitError = !limitOk
          ? context.l10n.errorAmountExample(moneyInput(125050, _prefs.numerals))
          : (limit == null || limit <= 0)
          ? context.l10n.errorLimit
          : null;
      _debtError = _editing == null && !debtOk
          ? context.l10n.errorAmountExample(moneyInput(125050, _prefs.numerals))
          : null;
      _daysError = _cut == null || _due == null ? context.l10n.errorDays : null;
    });
    if ([
      _bankError,
      _nameError,
      _last4Error,
      _limitError,
      _debtError,
      _daysError,
    ].any((e) => e != null)) {
      Haptics.play(Haptic.error);
    }
    if ([
      _bankError,
      _nameError,
      _last4Error,
      _limitError,
      _debtError,
      _daysError,
    ].any((e) => e != null)) {
      return;
    }

    setState(() => _saving = true);
    final repo = ref.read(cardsRepoProvider);
    final edits = ref.read(userEditsProvider);
    final toast = ref.read(toastProvider.notifier);
    final l10n = context.l10n;
    final sheet = SheetController.of(context);
    try {
      final editing = _editing;
      if (editing == null) {
        final id = await repo.add(
          name: name,
          bankName: bank,
          last4: last4.isEmpty ? null : last4,
          theme: _theme,
          pattern: _pattern,
          limitKurus: limit!,
          debtKurus: debt!,
          statementDay: _cut!,
          dueDay: _due!,
        );
        undoToast(toast, l10n.cardAdded, () => repo.remove(id));
      } else {
        await edits.over(
          [editing.card],
          () => repo.update(
            editing.card.id,
            name: name,
            bankName: bank,
            last4: last4.isEmpty ? null : last4,
            theme: _theme,
            pattern: _pattern,
            limitKurus: limit!,
            statementDay: _cut!,
            dueDay: _due!,
          ),
        );
        undoToast(
          toast,
          l10n.cardUpdated(name),
          () => repo.restore(editing.card),
        );
      }
      // The user may have closed the sheet while it saved.
      if (mounted) sheet.close();
    } catch (_) {
      if (mounted) setState(() => _saving = false);
      failedToast(toast);
    }
  }

  CardFaceData _preview(AppPrefs prefs) {
    final limit = parseMoney(_limit.text.trim()) ?? 0;
    final debt =
        _editing?.debtKurus ?? _input.read(limit: limit, blank: 0).$1 ?? 0;
    final name = _name.text.trim();
    final bank = _bank.text.trim();
    return CardFaceData(
      name: name.isEmpty ? context.l10n.cardNameLabel : name,
      bank: bank.isEmpty ? context.l10n.cardBankLabel : bank,
      last4: RegExp(r'^\d{4}$').hasMatch(_last4.text) ? _last4.text : null,
      theme: _theme,
      art: _pattern,
      debtText: prefs.money(debt.abs()),
      debtLabel: debt < 0
          ? context.l10n.cardOverpaid
          : context.l10n.cardDebtWord,
      leftText: context.l10n.cardLimitLine(prefs.money(limit)),
      dueText: _cut == null || _due == null
          ? null
          : context.l10n.cardDaysLine('$_cut', '$_due'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(prefsProvider);
    final c = context.colors;

    Widget dayTile(_DayField f, String label, int? day) {
      final on = _active == f;
      return Expanded(
        child: MergeSemantics(
          child: Semantics(
            selected: on,
            child: Pressable(
              borderRadius: BorderRadius.circular(Radii.field),
              onTap: () => setState(() => _active = f),
              haptic: Haptic.select,
              child: Container(
                constraints: const BoxConstraints(minHeight: 56),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: on ? c.accentSoft : c.card,
                  borderRadius: BorderRadius.circular(Radii.field),
                  border: Border.all(color: on ? c.accent : c.line),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(label, style: walletText(context, 12, color: c.muted)),
                    Text(
                      day == null
                          ? context.l10n.cardPick
                          : context.l10n.cardDayOfMonth('$day'),
                      style: walletText(context, 15, weight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final chosen = _active == _DayField.cut ? _cut : _due;
    final fields = <Widget>[
      LayoutBuilder(
        builder: (context, box) => Center(
          child: CardFace(
            data: _preview(prefs),
            width: math.min(box.maxWidth, CardFace.designSize.width),
          ),
        ),
      ),
      Semantics(
        container: true,
        label: context.l10n.cardColorLabel,
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: 4,
          children: [
            for (final (i, skin) in cardSkins.indexed)
              MergeSemantics(
                child: Semantics(
                  selected: i == _theme,
                  child: Pressable(
                    semanticLabel: cardSkinName(context.l10n, i),
                    borderRadius: BorderRadius.circular(22),
                    onTap: () => setState(() => _theme = i),
                    haptic: Haptic.select,
                    child: SizedBox(
                      width: 44,
                      height: 44,
                      child: Center(
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: skin.stops,
                              stops: skin.positions,
                            ),
                            border: Border.all(
                              color: i == _theme ? c.accent : skin.edge,
                              width: i == _theme ? 2 : 1,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      Semantics(
        container: true,
        label: context.l10n.cardPatternLabel,
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: 4,
          children: [
            for (final i in List.generate(cardPatternCount, (i) => i))
              MergeSemantics(
                child: Semantics(
                  selected: i == _pattern,
                  child: Pressable(
                    semanticLabel: cardPatternName(context.l10n, i),
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => setState(() => _pattern = i),
                    haptic: Haptic.select,
                    child: SizedBox(
                      width: 60,
                      height: 44,
                      child: Center(
                        child: _PatternChip(
                          skin: skinOf(_theme),
                          pattern: i,
                          picked: i == _pattern,
                          accent: c.accent,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      MTextField(
        label: context.l10n.cardBankLabel,
        controller: _bank,
        maxLength: 40,
        errorText: _bankError,
      ),
      MTextField(
        label: context.l10n.cardNameLabel,
        controller: _name,
        maxLength: 40,
        errorText: _nameError,
      ),
      MTextField(
        label: context.l10n.cardLast4Label,
        controller: _last4,
        maxLength: 4,
        keyboardType: TextInputType.number,
        hint: context.l10n.cardOptional,
        errorText: _last4Error,
      ),
      MTextField(
        label: context.l10n.cardLimitLabel,
        controller: _limit,
        hint: amountHint(_editing?.card.limitKurus, _prefs, null),
        keyboardType: _amountKeys,
        errorText: _limitError,
      ),
      if (_editing == null) ...[
        MTextField(
          label: context.l10n.cardDebtLabel,
          controller: _input.debt,
          hint: '0',
          keyboardType: _amountKeys,
          errorText: _input.typedLeft ? null : _debtError,
        ),
        MTextField(
          label: context.l10n.cardLeftLabel,
          controller: _input.left,
          keyboardType: _amountKeys,
          errorText: _input.typedLeft ? _debtError : null,
        ),
        FormNote(context.l10n.cardDebtNote),
      ],
      Row(
        children: [
          dayTile(_DayField.cut, context.l10n.cardCutDay, _cut),
          const SizedBox(width: 10),
          dayTile(_DayField.due, context.l10n.cardDueDay, _due),
        ],
      ),
      DayGrid(selected: chosen, onPick: _pickDay),
      if (_daysError != null)
        Text(_daysError!, style: walletText(context, 12, color: c.danger)),
      MButton(
        label: _editing == null
            ? context.l10n.cardAddButton
            : context.l10n.actionSave,
        onPressed: _saving ? null : _save,
      ),
    ];

    return SubmitOnEnter(
      onSubmit: _saving ? null : _save,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, f) in fields.indexed) ...[
            if (i > 0) const SizedBox(height: 12),
            f,
          ],
        ],
      ),
    );
  }
}

/// "Borcu düzelt": the card's debt as of now.
SheetPage cardDebtPage(CardView card) => SheetPage(
  titleOf: (l10n) => l10n.cardFixDebt,
  builder: (_) => _DebtForm(card),
);

class _DebtForm extends ConsumerStatefulWidget {
  const _DebtForm(this.v);

  final CardView v;

  @override
  ConsumerState<_DebtForm> createState() => _DebtFormState();
}

class _DebtFormState extends ConsumerState<_DebtForm> {
  // Read in initState: controllers may first be touched in dispose.
  late final AppPrefs _prefs;
  late final _input = _DebtInput(
    limit: () => widget.v.card.limitKurus,
    hidden: _prefs.hideAmounts,
    debt: amountPrefill(widget.v.debtKurus, _prefs),
  );
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _prefs = ref.read(prefsProvider);
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final (debt, ok) = _input.read(
      limit: widget.v.card.limitKurus,
      blank: blankMeans(widget.v.debtKurus, _prefs, 0),
    );
    setState(
      () => _error = ok
          ? null
          : context.l10n.errorAmountExample(
              moneyInput(125050, _prefs.numerals),
            ),
    );
    if (!ok) {
      Haptics.play(Haptic.error);
      return;
    }
    setState(() => _saving = true);
    final repo = ref.read(cardsRepoProvider);
    final edits = ref.read(userEditsProvider);
    final toast = ref.read(toastProvider.notifier);
    final l10n = context.l10n;
    final sheet = SheetController.of(context);
    final card = widget.v.card;
    try {
      await edits.over([card], () => repo.correctDebt(card.id, debt!));
      undoToast(toast, l10n.cardDebtFixed(card.name), () => repo.restore(card));
      // The user may have closed the sheet while it saved.
      if (mounted) sheet.close();
    } catch (_) {
      if (mounted) setState(() => _saving = false);
      failedToast(toast);
    }
  }

  @override
  Widget build(BuildContext context) => SubmitOnEnter(
    onSubmit: _saving ? null : _save,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        MTextField(
          label: context.l10n.cardDebtNow(widget.v.card.name),
          controller: _input.debt,
          hint: amountHint(widget.v.debtKurus, _prefs, null),
          keyboardType: _amountKeys,
          errorText: _input.typedLeft ? null : _error,
          autofocus: true,
        ),
        const SizedBox(height: 12),
        MTextField(
          label: context.l10n.cardLeftLabel,
          controller: _input.left,
          keyboardType: _amountKeys,
          errorText: _input.typedLeft ? _error : null,
        ),
        const SizedBox(height: 12),
        FormNote(context.l10n.cardDebtFixNote),
        const SizedBox(height: 12),
        MButton(
          label: context.l10n.actionSave,
          onPressed: _saving ? null : _save,
        ),
      ],
    ),
  );
}

/// A small card in the picked colour showing one pattern.
class _PatternChip extends StatelessWidget {
  const _PatternChip({
    required this.skin,
    required this.pattern,
    required this.picked,
    required this.accent,
  });

  final CardSkin skin;
  final int pattern;
  final bool picked;
  final Color accent;

  @override
  Widget build(BuildContext context) => Container(
    width: 52,
    height: 33,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(6),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: skin.stops,
        stops: skin.positions,
      ),
      border: Border.all(
        color: picked ? accent : skin.edge,
        width: picked ? 2 : 1,
      ),
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(5),
      child: CustomPaint(
        size: Size.infinite,
        // Fainter lines vanish this small.
        painter: CardPatternPainter(
          pattern: pattern,
          color: skin.fg.withValues(alpha: 0.4),
        ),
      ),
    ),
  );
}
