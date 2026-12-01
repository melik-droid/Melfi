import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/platform.dart';
import '../../app/prefs.dart';
import '../../app/today.dart';
import '../../core/format/dates.dart';
import '../../data/db/database.dart';
import '../../data/repos/recurring_repo.dart';
import '../../data/repos/wallet_settings.dart';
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

/// Adds a rule, or edits [rule]. [prefill] fills a new one.
SheetPage ruleFormPage({RecurringRule? rule, RuleDraft? prefill}) => SheetPage(
  title: rule?.name ?? 'Yeni tekrarlayan',
  padded: false,
  builder: (_) => _RuleForm(rule: rule, prefill: prefill),
);

const _side = EdgeInsets.symmetric(horizontal: 20);
const _weekdayShort = ['Pt', 'Sa', 'Ça', 'Pe', 'Cu', 'Ct', 'Pz'];
const _weekdayLong = [
  'Pazartesi',
  'Salı',
  'Çarşamba',
  'Perşembe',
  'Cuma',
  'Cumartesi',
  'Pazar',
];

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

  /// The next four dates these settings give.
  List<DateTime> _preview(DateTime today) {
    var from = today;
    final through = _rule?.generatedThrough;
    if (through != null && !through.isBefore(today)) {
      from = DateTime(through.year, through.month, through.day + 1);
    }
    var dates = occurrencesFrom(_schedule, from);
    if (_endKind == 'until') {
      dates = dates.takeWhile((d) => !d.isAfter(_endMonth.last));
    }
    return dates
        .take(_endKind == 'count' && _remaining < 4 ? _remaining : 4)
        .toList();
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
      _nameError = name.isEmpty ? 'Bir ad ver.' : null;
      _amountError = amountOk ? null : 'Tutarı 1.250,50 gibi yaz.';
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
    await _run('$name kaydedildi', (repo) async {
      if (rule == null) {
        final id = await repo.add(draft);
        return () => repo.undoAdd(id);
      }
      final added = await repo.update(rule.id, draft);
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

  Future<void> _togglePause(RecurringRule rule) =>
      _run(pauseMessage(rule), (repo) => flipPause(repo, rule));

  Future<void> _delete(RecurringRule rule) =>
      _run('${rule.name} silindi', (repo) async {
        final removal = await repo.delete(rule.id);
        return () => repo.undoDelete(removal);
      }, haptic: Haptic.warning);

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
    final preview = _preview(today);
    final monthly = amount == null || amount <= 0
        ? ''
        : ' · aylık ortalama '
              '${prefs.money(monthlyKurus(amount, _schedule))}';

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
                  semanticLabel: 'Tür',
                  segments: const [
                    MSegment('expense', 'Gider'),
                    MSegment('income', 'Gelir'),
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
                  label: 'Ad',
                  hint: 'Kira, Netflix…',
                  controller: _name,
                  maxLength: 40,
                  errorText: _nameError,
                  onChanged: (_) {
                    if (_nameError != null) setState(() => _nameError = null);
                  },
                ),
                const SizedBox(height: 12),
                MTextField(
                  label: _variable ? 'Tahmini tutar (₺)' : 'Tutar (₺)',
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
                    label: 'Tutar her seferinde değişiyor',
                    sub: 'Fatura gibi. Gününde tutarı sorar.',
                    value: _variable,
                    onChanged: (value) => setState(() {
                      _variable = value;
                      _auto = true;
                    }),
                  ),
                ),
                const _Heading('Sıklık'),
                _Chips<Frequency>(
                  options: const [
                    (Frequency.weekly, 'Haftalık', null),
                    (Frequency.monthly, 'Aylık', null),
                    (Frequency.quarterly, '3 ayda bir', null),
                    (Frequency.yearly, 'Yıllık', null),
                    (Frequency.custom, 'Özel', null),
                  ],
                  selected: _frequency,
                  onSelect: (value) => setState(() => _frequency = value),
                ),
                if (_frequency == Frequency.weekly) ...[
                  const _Heading('Hangi gün'),
                  _Chips<int>(
                    options: [
                      for (var i = 0; i < 7; i++)
                        (i + 1, _weekdayShort[i], _weekdayLong[i]),
                    ],
                    selected: _weekday,
                    onSelect: (value) => setState(() => _weekday = value),
                  ),
                ],
                if (_frequency == Frequency.custom) ...[
                  const _Heading('Her'),
                  _Stepper(
                    text: '$_every',
                    lessLabel: 'Aralığı azalt',
                    moreLabel: 'Aralığı artır',
                    onLess: _every > 1 ? () => setState(() => _every--) : null,
                    onMore: _every < 60 ? () => setState(() => _every++) : null,
                  ),
                  const SizedBox(height: 8),
                  MSegmented<IntervalUnit>(
                    semanticLabel: 'Aralık birimi',
                    segments: const [
                      MSegment(IntervalUnit.day, 'gün'),
                      MSegment(IntervalUnit.week, 'hafta'),
                      MSegment(IntervalUnit.month, 'ay'),
                    ],
                    value: _unit,
                    onChanged: (value) => setState(() => _unit = value),
                  ),
                  const _Heading('Başlangıç'),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: DateButton(
                      label: relativeDay(_start, today: today),
                      onTap: () =>
                          setState(() => _calendarOpen = !_calendarOpen),
                    ),
                  ),
                  Unfold(
                    open: _calendarOpen,
                    child: _calendarOpen
                        ? Column(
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
                          )
                        : null,
                  ),
                ],
                if (_frequency == Frequency.quarterly ||
                    _frequency == Frequency.yearly) ...[
                  _Heading(
                    _frequency == Frequency.yearly
                        ? 'Hangi ay'
                        : 'Başlangıç ayı',
                  ),
                  _Chips<int>(
                    options: [
                      for (var m = 1; m <= 12; m++)
                        (m, monthShort(m), monthName(m)),
                    ],
                    selected: _month,
                    onSelect: (value) => setState(() => _month = value),
                  ),
                ],
                if (_frequency != Frequency.weekly &&
                    _frequency != Frequency.custom) ...[
                  const _Heading('Ayın günü'),
                  _DayGrid(
                    selected: _day,
                    onSelect: (value) => setState(() => _day = value),
                  ),
                  const SizedBox(height: 8),
                  _Chips<int>(
                    options: const [(0, 'Ayın son günü', null)],
                    selected: _day,
                    onSelect: (value) => setState(() => _day = value),
                  ),
                ],
                _Heading(expense ? 'Neyle ödenir' : 'Nereye gelir'),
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
          const Padding(padding: _side, child: _Heading('Kategori')),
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
                const _Heading('Bitiş'),
                MSegmented<String>(
                  semanticLabel: 'Bitiş',
                  segments: const [
                    MSegment('never', 'Süresiz'),
                    MSegment('until', 'Tarihe kadar'),
                    MSegment('count', 'Sayıyla'),
                  ],
                  value: _endKind,
                  onChanged: (value) => setState(() => _endKind = value),
                ),
                if (_endKind == 'count') ...[
                  const SizedBox(height: 8),
                  _Stepper(
                    text: '$_remaining kez daha',
                    lessLabel: 'Bir kez az',
                    moreLabel: 'Bir kez fazla',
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
                          '${monthShort((YearMonth.of(today) + i).month)} '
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
                      label: 'Gününde kendiliğinden yaz',
                      sub: _auto
                          ? 'Listeye o gün eklenir.'
                          : 'Sen onaylayana kadar bekler.',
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
                      label: '1 gün önce haber ver',
                      value: _remind,
                      onChanged: (value) => setState(() => _remind = value),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Text(
                  '${describeSchedule(_schedule)}$monthly',
                  style: walletText(context, 13, color: c.muted),
                ),
                const SizedBox(height: 8),
                if (preview.isEmpty)
                  const FormNote('Bu ayarlarla sıradaki tarih yok.')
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
                            shortDate(date, today: today),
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
                  const FormNote(
                    'Bu kaydın hesabı ya da kartı arşivde. Yeni bir ödeme yolu '
                    'seç.',
                  ),
                ],
                const SizedBox(height: 16),
                MButton(
                  label: 'Kaydet',
                  onPressed: _saving ? null : () => _save(category, payment),
                ),
                if (rule != null) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: MButton(
                          label: rule.pausedAt != null
                              ? 'Devam ettir'
                              : 'Duraklat',
                          kind: MButtonKind.outline,
                          onPressed: _saving ? null : () => _togglePause(rule),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: MButton(
                          label: 'Sil',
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
                  semanticLabel: 'Ayın $day. günü',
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
