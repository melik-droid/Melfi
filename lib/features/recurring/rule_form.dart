import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/platform.dart';
import '../../app/prefs.dart';
import '../../app/today.dart';
import '../../core/format/money.dart';
import '../../data/db/database.dart';
import '../../data/repos/recurring_repo.dart';
import '../../data/repos/wallet_settings.dart';
import '../../data/sync/user_edits.dart';
import '../../design/design.dart';
import '../../domain/recurrence.dart';
import '../../domain/year_month.dart';
import '../categories/category_form.dart';
import '../ledger/calendar.dart';
import '../ledger/entry_parts.dart';
import '../ledger/ledger_model.dart';
import '../wallet/wallet_model.dart';
import '../wallet/wallet_motion.dart';
import '../wallet/wallet_ui.dart';
import 'recurring_model.dart';
import 'toggle_rule.dart';
import '../../l10n/l10n.dart';

/// Adds a rule, or edits [rule]. [prefill] fills a new one.
SheetPage ruleFormPage({RecurringRule? rule, RuleDraft? prefill}) => SheetPage(
  titleOf: (l10n) => rule?.name ?? l10n.ruleNew,
  padded: false,
  builder: (_) => _RuleForm(rule: rule, prefill: prefill),
);

const _side = EdgeInsets.symmetric(horizontal: 20);

class _RuleForm extends ConsumerStatefulWidget {
  const _RuleForm({required this.rule, required this.prefill});

  final RecurringRule? rule;
  final RuleDraft? prefill;

  @override
  ConsumerState<_RuleForm> createState() => _RuleFormState();
}

class _RuleFormState extends ConsumerState<_RuleForm> {
  final _name = TextEditingController();
  final _amount = TextEditingController();

  late String _kind;
  late bool _variable;
  late bool _auto;
  late bool _remind;
  late Frequency _frequency;
  late int _weekday;
  late int _day;
  late int _month;
  late int _every;
  late IntervalUnit _unit;
  late DateTime _start;
  late String _endKind;
  late YearMonth _endMonth;
  late int _remaining;
  PaymentRef? _payment;
  String? _categoryId;

  /// Whether to write the date that passed this month too; null until the
  /// user says.
  bool? _addMissed;

  bool _calendarOpen = false;
  bool _saving = false;
  String? _nameError;
  String? _amountError;

  RecurringRule? get _rule => widget.rule;

  /// The amount handed in with a prefill, if one was typed.
  int? get _prefilled {
    final amount = widget.prefill?.amountKurus ?? 0;
    return amount > 0 ? amount : null;
  }

  @override
  void initState() {
    super.initState();
    final today = ref.read(todayProvider);
    final prefs = ref.read(prefsProvider);
    final rule = _rule;
    final prefill = widget.prefill;
    final schedule = rule != null ? Schedule.of(rule) : prefill?.schedule;

    _kind = rule?.kind ?? prefill?.kind ?? 'expense';
    _name.text = rule?.name ?? prefill?.name ?? '';
    _amount.text = rule != null
        ? amountPrefill(rule.amountKurus, prefs)
        : amountPrefill(_prefilled, prefs);
    _variable = rule?.isVariable ?? prefill?.isVariable ?? false;
    _auto = _variable || (rule?.autoPost ?? prefill?.autoPost ?? true);
    _remind = rule?.remind ?? prefill?.remind ?? false;
    _frequency = schedule?.frequency ?? Frequency.monthly;
    _weekday = schedule?.weekday ?? today.weekday;
    _day = schedule?.dayOfMonth ?? today.day;
    _month = schedule?.anchorMonth ?? today.month;
    _every = schedule?.intervalCount ?? 1;
    _unit = schedule?.intervalUnit ?? IntervalUnit.month;
    _start = _frequency == Frequency.custom ? schedule!.startDate : today;
    _endKind = rule?.endKind ?? prefill?.endKind ?? 'never';
    _endMonth = rule?.endDate != null
        ? YearMonth.of(rule!.endDate!)
        : YearMonth.of(today) + 11;
    final written = ref.read(writtenProvider).value?[rule?.id] ?? 0;
    _remaining = rule?.endKind == 'count'
        // A finished rule has none left, and saving it must not add one.
        ? (rule!.endCount! - written).clamp(0, 999)
        : prefill?.remaining ?? 12;
    final id = rule?.cardId ?? rule?.accountId;
    _payment = rule != null
        ? PaymentRef(
            rule.cardId != null ? PaymentKind.card : PaymentKind.account,
            id!,
          )
        : prefill?.payment;
    _categoryId = rule?.categoryId ?? prefill?.categoryId;
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  Schedule get _schedule => Schedule(
    frequency: _frequency,
    weekday: _frequency == Frequency.weekly ? _weekday : null,
    dayOfMonth: switch (_frequency) {
      Frequency.monthly || Frequency.quarterly || Frequency.yearly => _day,
      _ => null,
    },
    anchorMonth: switch (_frequency) {
      Frequency.quarterly || Frequency.yearly => _month,
      _ => null,
    },
    intervalCount: _frequency == Frequency.custom ? _every : null,
    intervalUnit: _frequency == Frequency.custom ? _unit : null,
    startDate: _frequency == Frequency.custom
        ? _start
        : (_rule?.createdAt ?? ref.read(todayProvider)),
  );

  /// The dates [_rule] has written, or null while they load.
  List<RuleDate>? _written(Map<String, List<RuleDate>>? dates) {
    final rule = _rule;
    if (rule == null) return const [];
    return dates == null ? null : dates[rule.id] ?? const [];
  }

  /// The date of these settings that passed this month and can still be
  /// written.
  DateTime? _missed(DateTime today, List<RuleDate>? written) {
    if (written == null || (_endKind == 'count' && _remaining < 1)) return null;
    final date = missedDate(_schedule, today: today, written: written);
    if (date == null) return null;
    return _endKind == 'until' && date.isAfter(_endMonth.last) ? null : date;
  }

  /// A new rule adds the passed date unless told not to. On a saved one the
  /// user has to ask for it.
  bool get _addsMissed => _addMissed ?? _rule == null;

  /// The next four dates these settings give. A [missed] date that is added
  /// takes one of the count.
  List<DateTime> _preview(
    DateTime today,
    List<RuleDate>? written, {
    required bool missed,
  }) {
    var from = today;
    if (_rule case final rule?) {
      final through = editedThrough(
        rule.generatedThrough,
        frequency: _frequency,
        today: today,
        written: written ?? const [],
      );
      from = DateTime(through.year, through.month, through.day + 1);
    }
    var dates = occurrencesFrom(_schedule, from);
    if (_endKind == 'until') {
      dates = dates.takeWhile((d) => !d.isAfter(_endMonth.last));
    }
    final left = missed ? _remaining - 1 : _remaining;
    return dates.take(_endKind == 'count' && left < 4 ? left : 4).toList();
  }

  /// The chosen payment while it fits the kind. A new rule falls back to a
  /// default; a saved one never moves on its own.
  PaymentRef? _resolvePayment(Wallet wallet) {
    final chosen = _payment;
    final fits =
        chosen != null &&
        (chosen.kind == PaymentKind.card
            ? _kind == 'expense' &&
                  wallet.cards.any((c) => c.card.id == chosen.id)
            : wallet.accounts.any((a) => a.account.id == chosen.id));
    if (fits) return chosen;
    if (_rule != null && chosen != null && _kind == _rule!.kind) return null;
    if (_kind == 'expense') return wallet.defaultPayment;
    final account =
        wallet.accounts.where((a) => !a.isCash).firstOrNull ??
        wallet.accounts.firstOrNull;
    return account == null
        ? null
        : PaymentRef(PaymentKind.account, account.account.id);
  }

  Future<void> _save(Category? category, PaymentRef? payment) async {
    if (_saving) return;
    final name = _name.text.trim();
    final (amount, ok) = readAmount(
      _amount.text,
      blank: blankMeans(
        _rule?.amountKurus ?? _prefilled,
        ref.read(prefsProvider),
        null,
      ),
    );
    final amountOk = ok && amount != null && amount > 0;
    setState(() {
      _nameError = name.isEmpty ? context.l10n.ruleNameRequired : null;
      _amountError = amountOk
          ? null
          : context.l10n.errorAmountExample(
              moneyInput(125050, ref.read(prefsProvider).numerals),
            );
    });
    if (name.isEmpty || !amountOk || category == null || payment == null) {
      Haptics.play(Haptic.error);
      return;
    }
    setState(() => _saving = true);
    final draft = RuleDraft(
      kind: _kind,
      name: name,
      amountKurus: amount,
      isVariable: _variable,
      schedule: _schedule,
      endKind: _endKind,
      endDate: _endKind == 'until' ? _endMonth.last : null,
      remaining: _endKind == 'count' ? _remaining : null,
      autoPost: !_variable && _auto,
      remind: _remind,
      payment: payment,
      categoryId: category.id,
    );
    final rule = _rule;
    final edits = ref.read(userEditsProvider);
    final backfill = _addsMissed
        ? _missed(
            ref.read(todayProvider),
            _written(ref.read(ruleDatesProvider).value),
          )
        : null;
    await _run(context.l10n.ruleSaved(name), (repo) async {
      if (rule == null) {
        final id = await repo.add(draft, backfill: backfill);
        return () => repo.undoAdd(id);
      }
      final added = await edits.over([
        rule,
      ], () => repo.update(rule.id, draft, backfill: backfill));
      return () => repo.restore(rule, remove: added);
    });
  }

  /// Runs a change, leaves the form and offers its undo.
  Future<void> _run(
    String message,
    Future<Future<void> Function()> Function(RecurringRepo repo) change, {
    Haptic haptic = Haptic.success,
  }) async {
    setState(() => _saving = true);
    final repo = ref.read(recurringRepoProvider);
    final toast = ref.read(toastProvider.notifier);
    final sheet = SheetController.of(context);
    try {
      final undo = await change(repo);
      undoToast(toast, message, undo, haptic: haptic);
      if (!mounted) return;
      // Reached from the add sheet, the rule replaces what was being added,
      // so nothing is left to save there.
      widget.prefill != null ? sheet.close() : sheet.pop();
    } catch (_) {
      if (mounted) setState(() => _saving = false);
      failedToast(toast);
    }
  }

  Future<void> _togglePause(RecurringRule rule) {
    final edits = ref.read(userEditsProvider);
    return _run(
      pauseMessage(context.l10n, rule),
      (repo) => edits.over([rule], () => flipPause(repo, rule), revive: false),
    );
  }

  Future<void> _delete(RecurringRule rule) {
    final edits = ref.read(userEditsProvider);
    return _run(context.l10n.ruleDeleted(rule.name), (repo) async {
      final removal = await edits.over(
        [rule],
        () => repo.delete(rule.id),
        revive: false,
      );
      return () => repo.undoDelete(removal);
    }, haptic: Haptic.warning);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final prefs = ref.watch(prefsProvider);
    final today = ref.watch(todayProvider);
    final wallet = ref.watch(walletProvider).value;
    final categories = [
      for (final category
          in ref.watch(categoriesProvider).value ?? const <Category>[])
        if (category.kind == _kind) category,
    ];
    final category =
        categories.where((x) => x.id == _categoryId).firstOrNull ??
        categories.firstOrNull;
    final payment = wallet == null ? null : _resolvePayment(wallet);
    final rule = _rule;
    final expense = _kind == 'expense';
    final (typed, typedOk) = readAmount(_amount.text);
    final amount = typedOk && typed != null
        ? typed
        : rule?.amountKurus ?? _prefilled;
    final written = _written(ref.watch(ruleDatesProvider).value);
    final missed = _missed(today, written);
    final preview = _preview(
      today,
      written,
      missed: missed != null && _addsMissed,
    );
    final monthly = amount == null || amount <= 0
        ? ''
        : context.l10n.ruleMonthlyAverage(
            prefs.money(monthlyKurus(amount, _schedule)),
          );

    return SubmitOnEnter(
      onSubmit: _saving ? null : () => _save(category, payment),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: _side,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                MSegmented<String>(
                  semanticLabel: context.l10n.ruleKind,
                  segments: [
                    MSegment('expense', context.l10n.kindExpense),
                    MSegment('income', context.l10n.kindIncome),
                  ],
                  value: _kind,
                  onChanged: (value) => setState(() {
                    _kind = value;
                    _categoryId = null;
                    _payment = null;
                  }),
                ),
                const SizedBox(height: 14),
                MTextField(
                  label: context.l10n.ruleName,
                  hint: context.l10n.ruleNameHint,
                  controller: _name,
                  maxLength: 40,
                  errorText: _nameError,
                  onChanged: (_) {
                    if (_nameError != null) setState(() => _nameError = null);
                  },
                ),
                const SizedBox(height: 12),
                MTextField(
                  label: _variable
                      ? context.l10n.ruleEstimatedAmount
                      : context.l10n.ruleAmountLabel,
                  hint: amountHint(rule?.amountKurus ?? _prefilled, prefs, '0'),
                  controller: _amount,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  errorText: _amountError,
                  onChanged: (_) => setState(() => _amountError = null),
                ),
                const SizedBox(height: 12),
                MCard(
                  padding: EdgeInsets.zero,
                  child: MSwitchRow(
                    label: context.l10n.ruleVariable,
                    sub: context.l10n.ruleVariableSub,
                    value: _variable,
                    onChanged: (value) => setState(() {
                      _variable = value;
                      _auto = true;
                    }),
                  ),
                ),
                _Heading(context.l10n.ruleFrequency),
                _Chips<Frequency>(
                  options: [
                    (Frequency.weekly, context.l10n.ruleWeekly, null),
                    (Frequency.monthly, context.l10n.ruleMonthly, null),
                    (Frequency.quarterly, context.l10n.ruleQuarterly, null),
                    (Frequency.yearly, context.l10n.ruleYearly, null),
                    (Frequency.custom, context.l10n.ruleCustom, null),
                  ],
                  selected: _frequency,
                  onSelect: (value) => setState(() => _frequency = value),
                ),
                if (_frequency == Frequency.weekly) ...[
                  _Heading(context.l10n.ruleWhichDay),
                  _Chips<int>(
                    options: [
                      for (var i = 0; i < 7; i++)
                        (
                          i + 1,
                          context.l10n.weekdayInitial('${i + 1}'),
                          context.l10n.weekdayName('${i + 1}'),
                        ),
                    ],
                    selected: _weekday,
                    onSelect: (value) => setState(() => _weekday = value),
                  ),
                ],
                if (_frequency == Frequency.custom) ...[
                  _Heading(context.l10n.ruleEvery),
                  _Stepper(
                    text: '$_every',
                    lessLabel: context.l10n.ruleIntervalLess,
                    moreLabel: context.l10n.ruleIntervalMore,
                    onLess: _every > 1 ? () => setState(() => _every--) : null,
                    onMore: _every < 60 ? () => setState(() => _every++) : null,
                  ),
                  const SizedBox(height: 8),
                  MSegmented<IntervalUnit>(
                    semanticLabel: context.l10n.ruleIntervalUnit,
                    segments: [
                      MSegment(IntervalUnit.day, context.l10n.ruleUnitDay),
                      MSegment(IntervalUnit.week, context.l10n.ruleUnitWeek),
                      MSegment(IntervalUnit.month, context.l10n.ruleUnitMonth),
                    ],
                    value: _unit,
                    onChanged: (value) => setState(() => _unit = value),
                  ),
                  _Heading(context.l10n.ruleStart),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: DateButton(
                      label: context.l10n.relativeDay(_start, today: today),
                      onTap: () =>
                          setState(() => _calendarOpen = !_calendarOpen),
                    ),
                  ),
                  Unfold(
                    open: _calendarOpen,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 10),
                        MonthCalendar(
                          forward: true,
                          selected: _start,
                          today: today,
                          onPick: (d) => setState(() {
                            _start = d;
                            _calendarOpen = false;
                          }),
                        ),
                      ],
                    ),
                  ),
                ],
                if (_frequency == Frequency.quarterly ||
                    _frequency == Frequency.yearly) ...[
                  _Heading(
                    _frequency == Frequency.yearly
                        ? context.l10n.ruleWhichMonth
                        : context.l10n.ruleStartMonth,
                  ),
                  _Chips<int>(
                    options: [
                      for (var m = 1; m <= 12; m++)
                        (
                          m,
                          context.l10n.monthAbbr(m),
                          context.l10n.monthName(m),
                        ),
                    ],
                    selected: _month,
                    onSelect: (value) => setState(() => _month = value),
                  ),
                ],
                if (_frequency != Frequency.weekly &&
                    _frequency != Frequency.custom) ...[
                  _Heading(context.l10n.ruleDayOfMonth),
                  _DayGrid(
                    selected: _day,
                    onSelect: (value) => setState(() => _day = value),
                  ),
                  const SizedBox(height: 8),
                  _Chips<int>(
                    options: [(0, context.l10n.ruleLastDay, null)],
                    selected: _day,
                    onSelect: (value) => setState(() => _day = value),
                  ),
                ],
                _Heading(
                  expense
                      ? context.l10n.rulePaidWith
                      : context.l10n.ruleArrivesIn,
                ),
              ],
            ),
          ),
          if (wallet != null)
            PaymentStrip(
              cards: expense ? wallet.cards : const [],
              accounts: wallet.accounts,
              selected: payment,
              prefs: prefs,
              onSelect: (value) => setState(() => _payment = value),
            ),
          Padding(padding: _side, child: _Heading(context.l10n.labelCategory)),
          CategoryStrip(
            categories: categories,
            selectedId: category?.id,
            onSelect: (id) => setState(() => _categoryId = id),
            onNew: () => SheetController.of(context).push(
              categoryFormPage(
                kind: _kind,
                kindFixed: true,
                onSaved: (id) {
                  if (mounted) setState(() => _categoryId = id);
                },
              ),
            ),
          ),
          Padding(
            padding: _side,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Heading(context.l10n.ruleEnd),
                MSegmented<String>(
                  semanticLabel: context.l10n.ruleEnd,
                  segments: [
                    MSegment('never', context.l10n.ruleEndNever),
                    MSegment('until', context.l10n.ruleEndUntil),
                    MSegment('count', context.l10n.ruleEndCount),
                  ],
                  value: _endKind,
                  onChanged: (value) => setState(() => _endKind = value),
                ),
                if (_endKind == 'count') ...[
                  const SizedBox(height: 8),
                  _Stepper(
                    text: context.l10n.ruleTimesLeft(_remaining),
                    lessLabel: context.l10n.ruleOneLess,
                    moreLabel: context.l10n.ruleOneMore,
                    onLess: _remaining > 1
                        ? () => setState(() => _remaining--)
                        : null,
                    onMore: _remaining < 999
                        ? () => setState(() => _remaining++)
                        : null,
                  ),
                ],
              ],
            ),
          ),
          if (_endKind == 'until')
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: HStrip(
                gap: 6,
                padding: _side,
                children: [
                  for (var i = 0; i < 24; i++)
                    _Chip(
                      label:
                          '${context.l10n.monthAbbr((YearMonth.of(today) + i).month)} '
                          '${(YearMonth.of(today) + i).year}',
                      selected: YearMonth.of(today) + i == _endMonth,
                      onTap: () =>
                          setState(() => _endMonth = YearMonth.of(today) + i),
                    ),
                ],
              ),
            ),
          Padding(
            padding: _side,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!_variable) ...[
                  const SizedBox(height: 14),
                  MCard(
                    padding: EdgeInsets.zero,
                    child: MSwitchRow(
                      label: context.l10n.ruleAutoPost,
                      sub: _auto
                          ? context.l10n.ruleAutoPostOn
                          : context.l10n.ruleAutoPostOff,
                      value: _auto,
                      onChanged: (value) => setState(() => _auto = value),
                    ),
                  ),
                ],
                if (ref.watch(phoneProvider)) ...[
                  const SizedBox(height: 14),
                  MCard(
                    padding: EdgeInsets.zero,
                    child: MSwitchRow(
                      label: context.l10n.ruleRemind,
                      value: _remind,
                      onChanged: (value) => setState(() => _remind = value),
                    ),
                  ),
                ],
                if (missed != null) ...[
                  const SizedBox(height: 14),
                  MCard(
                    padding: EdgeInsets.zero,
                    child: MSwitchRow(
                      label: context.l10n.ruleMissed(
                        context.l10n.dayAndMonth(missed),
                      ),
                      sub: _auto && !_variable
                          ? context.l10n.ruleMissedPosted
                          : context.l10n.ruleAutoPostOff,
                      value: _addsMissed,
                      onChanged: (value) => setState(() => _addMissed = value),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Text(
                  '${describeSchedule(context.l10n, _schedule)}$monthly',
                  style: walletText(context, 13, color: c.muted),
                ),
                const SizedBox(height: 8),
                if (preview.isEmpty)
                  FormNote(context.l10n.ruleNoNextDate)
                else
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final (i, date) in preview.indexed)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: i == 0 ? c.accent : c.card,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: i == 0 ? c.accent : c.line,
                            ),
                          ),
                          child: Text(
                            context.l10n.shortDate(date, today: today),
                            style: walletText(
                              context,
                              12,
                              color: i == 0 ? c.onAccent : c.text,
                            ),
                          ),
                        ),
                    ],
                  ),
                if (rule != null && wallet != null && payment == null) ...[
                  const SizedBox(height: 14),
                  FormNote(context.l10n.ruleArchivedWarning),
                ],
                const SizedBox(height: 16),
                MButton(
                  label: context.l10n.actionSave,
                  onPressed: _saving ? null : () => _save(category, payment),
                ),
                if (rule != null) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: MButton(
                          label: rule.pausedAt != null
                              ? context.l10n.ruleResume
                              : context.l10n.rulePause,
                          kind: MButtonKind.outline,
                          onPressed: _saving ? null : () => _togglePause(rule),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: MButton(
                          label: context.l10n.actionDelete,
                          kind: MButtonKind.danger,
                          onPressed: _saving ? null : () => _delete(rule),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 8),
    child: Text(text, style: walletText(context, 13, weight: FontWeight.w600)),
  );
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.semanticLabel,
  });

  final String label;
  final String? semanticLabel;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    const radius = BorderRadius.all(Radius.circular(999));
    return MergeSemantics(
      child: Semantics(
        selected: selected,
        child: Pressable(
          semanticLabel: semanticLabel ?? label,
          borderRadius: radius,
          onTap: onTap,
          haptic: selected ? null : Haptic.select,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: selected ? c.text : c.card,
              borderRadius: radius,
              border: Border.all(color: selected ? c.text : c.line),
            ),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Text(
                label,
                style: walletText(
                  context,
                  13,
                  weight: FontWeight.w500,
                  color: selected ? c.bg : c.text,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One choice of several; each option is (value, label, spoken label).
class _Chips<T> extends StatelessWidget {
  const _Chips({
    required this.options,
    required this.selected,
    required this.onSelect,
  });

  final List<(T, String, String?)> options;
  final T selected;
  final ValueChanged<T> onSelect;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final (value, label, spoken) in options)
        _Chip(
          label: label,
          semanticLabel: spoken,
          selected: value == selected,
          onTap: () => onSelect(value),
        ),
    ],
  );
}

class _DayGrid extends StatelessWidget {
  const _DayGrid({required this.selected, required this.onSelect});

  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final columns = (box.maxWidth / 44).floor().clamp(5, 7);
      final cell = box.maxWidth / columns;
      return Wrap(
        children: [
          for (var day = 1; day <= 31; day++)
            SizedBox(
              width: cell,
              height: 44,
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: _Chip(
                  label: '$day',
                  semanticLabel: context.l10n.ruleDayOfMonthSemantic(day),
                  selected: day == selected,
                  onTap: () => onSelect(day),
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.text,
    required this.lessLabel,
    required this.moreLabel,
    required this.onLess,
    required this.onMore,
  });

  final String text;
  final String lessLabel;
  final String moreLabel;
  final VoidCallback? onLess;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      MIconButton(
        icon: Lu.minus,
        label: lessLabel,
        haptic: Haptic.select,
        onPressed: onLess,
      ),
      Expanded(
        child: Center(
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: walletText(context, 15, weight: FontWeight.w600),
          ),
        ),
      ),
      MIconButton(
        icon: Lu.plus,
        label: moreLabel,
        haptic: Haptic.select,
        onPressed: onMore,
      ),
    ],
  );
}
