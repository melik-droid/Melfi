import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../app/today.dart';
import '../../core/format/dates.dart';
import '../../core/format/keypad.dart';
import '../../core/format/money.dart';
import '../../data/db/database.dart';
import '../../data/repos/moves_repo.dart';
import '../../data/repos/wallet_settings.dart';
import '../../design/design.dart';
import '../../data/repos/recurring_repo.dart';
import '../../domain/recurrence.dart';
import '../recurring/rule_form.dart';
import '../../domain/installments.dart';
import '../../domain/ledger.dart';
import '../categories/category_form.dart';
import '../wallet/wallet_model.dart';
import '../wallet/wallet_motion.dart';
import '../wallet/wallet_ui.dart';
import 'calendar.dart';
import 'entry_parts.dart';
import 'ledger_model.dart';
import 'save_entry.dart';

/// Existing entry prefill when opening the add/edit sheet to edit a record.
class EntryEdit {
  const EntryEdit({
    required this.ref,
    required this.kind,
    required this.amountKurus,
    required this.date,
    this.note,
    required this.categoryId,
    required this.payment,
    this.installments = 1,
    this.isLoan = false,
  });

  factory EntryEdit.fromView(MoveView v) {
    final m = v.move;
    if (v.purchase case final p?) {
      return EntryEdit(
        ref: PurchaseRef(p.id),
        kind: EntryKind.expense,
        amountKurus: p.totalKurus,
        date: p.purchaseDate,
        note: p.note,
        categoryId: p.categoryId,
        payment: PaymentRef(PaymentKind.card, p.cardId),
        installments: p.installmentCount,
      );
    }
    if (m.purchaseId != null) {
      throw ArgumentError.value(v, 'v', 'installment is missing its purchase');
    }
    final kind = switch (m.kind) {
      'expense' => EntryKind.expense,
      'income' => EntryKind.income,
      _ => throw ArgumentError.value(
        m.kind,
        'v.move.kind',
        'not editable here',
      ),
    };
    final payment = m.cardId != null
        ? PaymentRef(PaymentKind.card, m.cardId!)
        : PaymentRef(PaymentKind.account, m.accountId!);
    return EntryEdit(
      ref: MoveRef(m.id),
      kind: kind,
      amountKurus: m.amountKurus,
      date: m.date,
      note: m.note,
      categoryId: m.categoryId ?? '',
      payment: payment,
      isLoan: m.loanId != null,
    );
  }

  final EntryRef ref;
  final EntryKind kind;
  final int amountKurus;
  final DateTime date;
  final String? note;
  final String categoryId;
  final PaymentRef payment;
  final int installments;

  /// A loan's installment: it stays a single expense.
  final bool isLoan;
}

/// Add or edit an income or expense inside a bottom sheet.
SheetPage entryPage({
  EntryKind kind = EntryKind.expense,
  PaymentRef? payment,
  EntryEdit? editing,
}) {
  final kindBus = _KindBus(editing?.kind ?? kind);
  return SheetPage(
    title: editing == null ? 'Hareket ekle' : 'Hareketi düzenle',
    padded: false,
    header: editing?.isLoan ?? false
        ? null
        : (_) => _KindHeader(kindBus: kindBus),
    builder: (_) => _EntrySheet(
      kindBus: kindBus,
      initialPayment: payment,
      editing: editing,
    ),
  );
}

/// Opens the add income/expense bottom sheet.
void openEntry(
  BuildContext context, {
  EntryKind kind = EntryKind.expense,
  PaymentRef? payment,
}) => showMelfiSheet<void>(context, entryPage(kind: kind, payment: payment));

/// Shares the active [EntryKind] between the sheet header and body and
/// disposes itself once both have unmounted, regardless of disposal order.
class _KindBus extends ValueNotifier<EntryKind> {
  _KindBus(super.value);

  int _refs = 0;

  void retain() => _refs++;

  void release() {
    if (--_refs == 0) dispose();
  }
}

class _KindHeader extends StatefulWidget {
  const _KindHeader({required this.kindBus});

  final _KindBus kindBus;

  @override
  State<_KindHeader> createState() => _KindHeaderState();
}

class _KindHeaderState extends State<_KindHeader> {
  @override
  void initState() {
    super.initState();
    widget.kindBus.retain();
    widget.kindBus.addListener(_redraw);
  }

  @override
  void dispose() {
    widget.kindBus.removeListener(_redraw);
    widget.kindBus.release();
    super.dispose();
  }

  void _redraw() => setState(() {});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(end: 8),
    child: Align(
      alignment: AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 184),
        child: MSegmented<EntryKind>(
          semanticLabel: 'Tür',
          segments: const [
            MSegment(EntryKind.expense, 'Gider'),
            MSegment(EntryKind.income, 'Gelir'),
          ],
          value: widget.kindBus.value,
          onChanged: (next) => widget.kindBus.value = next,
        ),
      ),
    ),
  );
}

class _EntrySheet extends ConsumerStatefulWidget {
  const _EntrySheet({
    required this.kindBus,
    required this.initialPayment,
    required this.editing,
  });

  final _KindBus kindBus;
  final PaymentRef? initialPayment;
  final EntryEdit? editing;

  @override
  ConsumerState<_EntrySheet> createState() => _EntrySheetState();
}

class _EntrySheetState extends ConsumerState<_EntrySheet> {
  final _sheetFocus = FocusNode(debugLabel: 'entrySheet');

  /// A phone or tablet, also when a browser on one reports it.
  static bool get _touch =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
  final _noteFocus = FocusNode(debugLabel: 'entryNote');
  late final TextEditingController _note = TextEditingController(
    text: widget.editing?.note ?? '',
  );

  late EntryKind _kind;
  late String _typed;
  late bool _hiddenAmount;
  late String? _manualCategoryId;
  late PaymentRef? _selectedPayment;
  DateTime? _pickedDate;
  bool _calendarOpen = false;
  late int _installments;
  late bool _customInstallments;
  late int _customCount;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final edit = widget.editing;
    final hideAmounts = ref.read(prefsProvider).hideAmounts;
    widget.kindBus.retain();
    _kind = widget.kindBus.value;
    _hiddenAmount = edit != null && hideAmounts;
    _typed = edit == null || _hiddenAmount ? '' : typedFrom(edit.amountKurus);
    _manualCategoryId = edit?.categoryId;
    _selectedPayment = edit?.payment ?? widget.initialPayment;
    _pickedDate = edit == null ? null : dateOnly(edit.date);
    final initialInstallments = edit?.installments ?? 1;
    _installments = initialInstallments;
    _customInstallments = !InstallmentPicker.presets.contains(
      initialInstallments,
    );
    _customCount = _customInstallments
        ? initialInstallments.clamp(
            InstallmentPicker.minCustom,
            InstallmentPicker.maxCustom,
          )
        : 4;
    widget.kindBus.addListener(_onKindChanged);
  }

  @override
  void dispose() {
    widget.kindBus.removeListener(_onKindChanged);
    widget.kindBus.release();
    _note.dispose();
    _noteFocus.dispose();
    _sheetFocus.dispose();
    super.dispose();
  }

  void _resetInstallments() {
    _installments = 1;
    _customInstallments = false;
    _customCount = 4;
  }

  void _onKindChanged() {
    final next = widget.kindBus.value;
    if (next == _kind) return;
    setState(() {
      _kind = next;
      _manualCategoryId = null;
      _selectedPayment = null;
      _resetInstallments();
    });
  }

  void _toggleCalendar() {
    if (_noteFocus.hasFocus) _sheetFocus.requestFocus();
    setState(() => _calendarOpen = !_calendarOpen);
  }

  void _pickDate(DateTime day) {
    setState(() {
      _pickedDate = dateOnly(day);
      _calendarOpen = false;
    });
    _sheetFocus.requestFocus();
  }

  void _onInstallmentSegment(int value) {
    if (_noteFocus.hasFocus) _sheetFocus.requestFocus();
    setState(() {
      if (value == 0) {
        _customInstallments = true;
        _installments = _customCount;
      } else {
        _customInstallments = false;
        _installments = value;
      }
    });
  }

  void _onCustomInstallment(int value) {
    if (_noteFocus.hasFocus) _sheetFocus.requestFocus();
    final clamped = value.clamp(
      InstallmentPicker.minCustom,
      InstallmentPicker.maxCustom,
    );
    setState(() {
      _customInstallments = true;
      _customCount = clamped;
      _installments = clamped;
    });
  }

  String _installmentNote({
    required int count,
    required int amount,
    required int statementDay,
    required DateTime date,
    required DateTime today,
    required AppPrefs prefs,
  }) {
    if (count <= 1) return 'Tek çekim';
    final firstCut = installmentCuts(statementDay, date, count).first;
    final cutText = shortDate(firstCut, today: today);
    if (amount <= 0) {
      return '$count taksit · ilk taksit $cutText ekstresinde';
    }
    return '$count × ${prefs.money(amount ~/ count)} · '
        'ilk taksit $cutText ekstresinde';
  }

  int get _amountKurus =>
      _hiddenAmount ? widget.editing!.amountKurus : typedKurus(_typed);

  void _onKey(String key) {
    if (!_sheetFocus.hasPrimaryFocus) _sheetFocus.requestFocus();
    setState(() {
      if (_hiddenAmount) {
        _hiddenAmount = false;
        _typed = pressKey('', key);
      } else {
        _typed = pressKey(_typed, key);
      }
    });
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    // Digits count wherever the focus is in the sheet, except in a field.
    final typing =
        FocusManager.instance.primaryFocus?.context
            ?.findAncestorStateOfType<EditableTextState>() !=
        null;
    if (typing) return KeyEventResult.ignored;
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final hw = HardwareKeyboard.instance;
    if (hw.isControlPressed || hw.isMetaPressed || hw.isAltPressed) {
      return KeyEventResult.ignored;
    }
    final mapped = mapHardwareKeypadKey(event);
    if (mapped == null) return KeyEventResult.ignored;
    _onKey(mapped);
    return KeyEventResult.handled;
  }

  ({Category? category, bool fromGuess}) _resolveCategory(
    List<Category> kindCategories,
  ) {
    if (_manualCategoryId != null) {
      final manual = kindCategories
          .where((c) => c.id == _manualCategoryId)
          .firstOrNull;
      if (manual != null) return (category: manual, fromGuess: false);
    }
    final note = _note.text;
    if (note.trim().isNotEmpty) {
      final guessed = guessCategory(note, kindCategories);
      if (guessed != null) return (category: guessed, fromGuess: true);
    }
    return (category: kindCategories.firstOrNull, fromGuess: false);
  }

  PaymentRef? _resolvePayment(Wallet wallet) {
    final available = <PaymentRef>[
      if (_kind == EntryKind.expense)
        for (final c in wallet.cards) PaymentRef(PaymentKind.card, c.card.id),
      for (final a in wallet.accounts)
        PaymentRef(PaymentKind.account, a.account.id),
    ];
    if (available.isEmpty) return null;
    if (_selectedPayment != null && available.contains(_selectedPayment)) {
      return _selectedPayment;
    }
    if (_kind == EntryKind.expense) {
      return available.contains(wallet.defaultPayment)
          ? wallet.defaultPayment
          : available.first;
    }
    if (wallet.defaultPayment.kind == PaymentKind.account &&
        available.contains(wallet.defaultPayment)) {
      return wallet.defaultPayment;
    }
    final firstBank = wallet.accounts.where((a) => !a.isCash).firstOrNull;
    if (firstBank != null) {
      return PaymentRef(PaymentKind.account, firstBank.account.id);
    }
    final cash = wallet.accounts.where((a) => a.isCash).firstOrNull;
    if (cash != null) {
      return PaymentRef(PaymentKind.account, cash.account.id);
    }
    return available.first;
  }

  void _openNewCategory() {
    SheetController.of(context).push(
      categoryFormPage(
        kind: _kind.name,
        kindFixed: true,
        onSaved: (id) {
          if (!mounted) return;
          setState(() => _manualCategoryId = id);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _sheetFocus.requestFocus();
          });
        },
      ),
    );
  }

  /// Opens the recurring editor filled with what is typed here.
  void _repeat(Category category, PaymentRef payment, DateTime date) {
    final note = _note.text.trim();
    final today = ref.read(todayProvider);
    SheetController.of(context).push(
      ruleFormPage(
        prefill: RuleDraft(
          kind: _kind.name,
          name: note.isEmpty ? category.name : note,
          amountKurus: _amountKurus,
          isVariable: false,
          schedule: Schedule(
            frequency: Frequency.monthly,
            dayOfMonth: date.day,
            startDate: today,
          ),
          autoPost: true,
          payment: payment,
          categoryId: category.id,
        ),
      ),
    );
  }

  Future<void> _save({
    required Category category,
    required PaymentRef payment,
    int? statementDay,
  }) async {
    if (_saving) return;
    final amount = _amountKurus;
    if (amount <= 0) return;

    setState(() => _saving = true);

    final repo = ref.read(movesRepoProvider);
    final toast = ref.read(toastProvider.notifier);
    final today = ref.read(todayProvider);
    final sheet = SheetController.of(context);
    final editing = widget.editing;
    final kind = _kind;
    final date = _pickedDate ?? today;
    final trimmedNote = _note.text.trim();
    final installments =
        kind == EntryKind.expense && payment.kind == PaymentKind.card
        ? _installments
        : 1;
    final draft = EntryDraft(
      kind: kind,
      amountKurus: amount,
      date: date,
      note: trimmedNote.isEmpty ? null : trimmedNote,
      categoryId: category.id,
      payment: payment,
      installments: installments,
    );

    try {
      if (editing == null) {
        await saveEntry(ref, draft, statementDay: statementDay);
      } else {
        final added = await repo.replace(editing.ref, draft);
        final message =
            firstInstallmentNote(
              draft,
              statementDay: statementDay,
              today: today,
            ) ??
            'Değişiklik kaydedildi';
        undoToast(toast, message, () => repo.undoReplace(added, editing.ref));
      }
      if (mounted) sheet.close();
    } catch (_) {
      if (mounted) setState(() => _saving = false);
      failedToast(toast);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final prefs = ref.watch(prefsProvider);
    final today = ref.watch(todayProvider);
    final wallet = ref.watch(walletProvider).value;
    final allCategories = ref.watch(categoriesProvider).value ?? const [];
    final kindCategories = [
      for (final cat in allCategories)
        if (cat.kind == _kind.name) cat,
    ];
    final (:category, :fromGuess) = _resolveCategory(kindCategories);
    final payment = wallet == null ? null : _resolvePayment(wallet);
    final selectedCard =
        _kind == EntryKind.expense &&
            payment != null &&
            payment.kind == PaymentKind.card &&
            wallet != null
        ? wallet.cards.where((cv) => cv.card.id == payment.id).firstOrNull
        : null;
    final date = _pickedDate ?? today;
    final dateLabel = relativeDay(date, today: today);
    final amount = _amountKurus;
    final canSave = amount > 0 && category != null && payment != null;

    final sectionLabelStyle = walletText(context, 12, color: c.muted);
    final saveLabel = amount <= 0
        ? 'Tutar gir'
        : _hiddenAmount
        ? 'Kaydet · ₺•••'
        : 'Kaydet · ${formatMoney(amount)}';
    final editing = widget.editing;

    return SubmitOnEnter(
      onSubmit: _saving || !canSave
          ? null
          : () => _save(
              category: category,
              payment: payment,
              statementDay: selectedCard?.card.statementDay,
            ),
      focusNode: _sheetFocus,
      child: Focus(
        focusNode: _sheetFocus,
        autofocus: true,
        onKeyEvent: _onKeyEvent,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: AmountDisplay(
                text: _hiddenAmount ? '₺•••' : typedText(_typed),
                empty: !_hiddenAmount && _typed.isEmpty,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: LayoutBuilder(
                builder: (context, box) => Row(
                  children: [
                    Expanded(
                      child: MTextField(
                        label: 'Not',
                        hint: 'Not: migros, kahve…',
                        controller: _note,
                        focusNode: _noteFocus,
                        maxLength: 60,
                        showLabel: false,
                        compact: true,
                        textInputAction: TextInputAction.done,
                        onChanged: (_) => setState(() {}),
                        onSubmitted: (_) => _sheetFocus.requestFocus(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: box.maxWidth * 0.55,
                      ),
                      child: DateButton(
                        label: dateLabel,
                        onTap: _toggleCalendar,
                      ),
                    ),
                    // A rule writes single records, so an installment
                    // purchase cannot repeat.
                    if (editing == null &&
                        !(_kind == EntryKind.expense &&
                            payment?.kind == PaymentKind.card &&
                            _installments > 1)) ...[
                      const SizedBox(width: 8),
                      MIconButton(
                        icon: Lu.repeat,
                        label: 'Tekrarlayan yap',
                        onPressed: category == null || payment == null
                            ? null
                            : () => _repeat(category, payment, date),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Unfold(
              open: _calendarOpen,
              child: _calendarOpen
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
                      child: MonthCalendar(
                        selected: date,
                        today: today,
                        onPick: _pickDate,
                      ),
                    )
                  : null,
            ),
            // The calendar takes the place of everything down to the keypad.
            Unfold(
              open: !_calendarOpen,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: LayoutBuilder(
                      builder: (context, box) => Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Kategori',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: sectionLabelStyle,
                            ),
                          ),
                          if (fromGuess) ...[
                            const SizedBox(width: 8),
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: box.maxWidth * 0.6,
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: AlignmentDirectional.centerEnd,
                                child: Text(
                                  'Nottan seçildi',
                                  maxLines: 1,
                                  style: sectionLabelStyle.copyWith(
                                    color: c.accent,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  CategoryStrip(
                    categories: kindCategories,
                    selectedId: category?.id,
                    onSelect: (id) {
                      if (_noteFocus.hasFocus) _sheetFocus.requestFocus();
                      setState(() => _manualCategoryId = id);
                    },
                    onNew: _openNewCategory,
                  ),
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Text(
                      _kind == EntryKind.expense
                          ? 'Neyle ödedin?'
                          : 'Nereye geldi?',
                      style: sectionLabelStyle,
                    ),
                  ),
                  const SizedBox(height: 4),
                  if (wallet != null)
                    PaymentStrip(
                      cards: _kind == EntryKind.expense
                          ? wallet.cards
                          : const [],
                      accounts: wallet.accounts,
                      selected: payment,
                      prefs: prefs,
                      onSelect: (ref) {
                        if (_noteFocus.hasFocus) _sheetFocus.requestFocus();
                        setState(() {
                          _selectedPayment = ref;
                          if (ref.kind != PaymentKind.card) {
                            _resetInstallments();
                          }
                        });
                      },
                    ),
                  Unfold(
                    open: selectedCard != null && !(editing?.isLoan ?? false),
                    child: selectedCard != null && !(editing?.isLoan ?? false)
                        ? InstallmentPicker(
                            count: _installments,
                            custom: _customInstallments,
                            note: _installmentNote(
                              count: _installments,
                              amount: amount,
                              statementDay: selectedCard.card.statementDay,
                              date: date,
                              today: today,
                              prefs: prefs,
                            ),
                            onSegmentChanged: _onInstallmentSegment,
                            onCustomChanged: _onCustomInstallment,
                          )
                        : null,
                  ),
                  // The web dialog takes its digits from the keyboard, unless the
                  // browser is a touch one, which would have none to offer.
                  if (!context.isWide || _touch) Keypad(onKey: _onKey),
                ],
              ),
            ),
            if (editing?.ref is PurchaseRef)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: FormNote(
                  'Değişiklik alışverişin ${editing!.installments} '
                  'taksidine birden uygulanır.',
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: MButton(
                label: saveLabel,
                onPressed: _saving || !canSave
                    ? null
                    : () => _save(
                        category: category,
                        payment: payment,
                        statementDay: selectedCard?.card.statementDay,
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
