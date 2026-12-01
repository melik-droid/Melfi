import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../app/today.dart';
import '../../core/format/dates.dart';
import '../../data/db/database.dart';
import '../../data/repos/debts_repo.dart';
import '../../data/repos/wallet_settings.dart';
import '../../design/design.dart';
import '../../domain/debts.dart';
import '../../domain/recurrence.dart';
import '../ledger/entry_parts.dart';
import '../recurring/rule_form.dart';
import '../wallet/day_grid.dart';
import '../wallet/wallet_model.dart';
import '../wallet/wallet_ui.dart';
import 'debts_model.dart';

/// A saved loan.
SheetPage loanFormPage(LoanView loan) => SheetPage(
  title: loan.loan.name,
  padded: false,
  builder: (_) => LoanForm(loan: loan),
);

/// The sheet that edits [rule]: the loan form for a loan's rule, which must
/// not change on its own.
SheetPage ruleOrLoanPage(RecurringRule rule) {
  final loanId = rule.loanId;
  if (loanId == null) return ruleFormPage(rule: rule);
  return SheetPage(
    title: rule.name,
    padded: false,
    builder: (_) => _LoanById(loanId),
  );
}

class _LoanById extends ConsumerStatefulWidget {
  const _LoanById(this.loanId);

  final String loanId;

  @override
  ConsumerState<_LoanById> createState() => _LoanByIdState();
}

class _LoanByIdState extends ConsumerState<_LoanById> {
  /// The loan as the sheet opened, so saving does not move the form.
  LoanView? _loan;

  @override
  Widget build(BuildContext context) {
    final loan = _loan ??= ref
        .watch(debtsProvider)
        .value
        ?.loans
        .where((l) => l.loan.id == widget.loanId)
        .firstOrNull;
    return loan == null ? const SizedBox.shrink() : LoanForm(loan: loan);
  }
}

const _side = EdgeInsets.symmetric(horizontal: 20);
const _amountKeys = TextInputType.numberWithOptions(decimal: true);

/// Adds a loan, or edits [loan].
class LoanForm extends ConsumerStatefulWidget {
  const LoanForm({super.key, this.loan});

  final LoanView? loan;

  @override
  ConsumerState<LoanForm> createState() => _LoanFormState();
}

class _LoanFormState extends ConsumerState<LoanForm> {
  LoanView? get _editing => widget.loan;

  // Read in initState: controllers may first be touched in dispose.
  late final AppPrefs _prefs;
  late final _name = TextEditingController(text: _editing?.loan.name);
  late final _bank = TextEditingController(text: _editing?.loan.bankName);
  late final _amount = TextEditingController(
    text: amountPrefill(_editing?.loan.installmentKurus, _prefs),
  );
  late final _total = TextEditingController(
    text: _editing?.loan.totalCount.toString(),
  );
  late final _paid = TextEditingController(
    text: _editing?.state.paid.toString(),
  );

  late int? _day = _editing?.loan.paymentDay;
  PaymentRef? _payment;
  bool _todayCounted = true;
  bool _saving = false;
  String? _nameError, _amountError, _totalError, _paidError;
  String? _dayError, _paymentError;

  @override
  void initState() {
    super.initState();
    _prefs = ref.read(prefsProvider);
    final loan = _editing?.loan;
    if (loan != null) {
      _payment = loan.cardId != null
          ? PaymentRef(PaymentKind.card, loan.cardId!)
          : PaymentRef(PaymentKind.account, loan.accountId!);
    }
    for (final c in [_amount, _total, _paid]) {
      c.addListener(_redraw);
    }
  }

  void _redraw() => setState(() {});

  @override
  void dispose() {
    for (final c in [_name, _bank, _amount, _total, _paid]) {
      c.dispose();
    }
    super.dispose();
  }

  /// The chosen payment while it is in use. A new loan starts at the default;
  /// a saved one never moves on its own.
  PaymentRef? _resolvePayment(Wallet wallet) {
    final chosen = _payment;
    if (chosen == null) return wallet.defaultPayment;
    final live = chosen.kind == PaymentKind.card
        ? wallet.cards.any((c) => c.card.id == chosen.id)
        : wallet.accounts.any((a) => a.account.id == chosen.id);
    return live ? chosen : null;
  }

  int? get _installment {
    final (amount, ok) = readAmount(
      _amount.text,
      blank: blankMeans(_editing?.loan.installmentKurus, _prefs, null),
    );
    return ok && amount != null && amount > 0 ? amount : null;
  }

  int? get _totalCount {
    final n = int.tryParse(_total.text.trim());
    return n != null && n >= 1 && n <= 360 ? n : null;
  }

  /// Blank is none paid.
  int? get _paidCount {
    final text = _paid.text.trim();
    final n = text.isEmpty ? 0 : int.tryParse(text);
    return n != null && n >= 0 && n <= 360 ? n : null;
  }

  bool _settled(DateTime today) {
    final loan = _editing;
    final day = _day;
    if (loan == null || day == null) return false;
    return monthSettled(
      today,
      day: day,
      oldDay: loan.loan.paymentDay,
      through: loan.rule.generatedThrough,
      written: loan.dates,
    );
  }

  /// Whether the form must ask if today's installment is already counted.
  bool _asksToday(DateTime today) {
    final day = _day;
    return day != null &&
        clampDay(today.year, today.month, day) == today &&
        !_settled(today);
  }

  /// "Kalan borç ₺X · sıradaki taksit 25 Ara", once the numbers allow it.
  String? _summary(DateTime today, AppPrefs prefs) {
    final amount = _installment;
    final total = _totalCount;
    final paid = _paidCount;
    if (amount == null || total == null || paid == null || paid > total) {
      return null;
    }
    final left = total - paid;
    final owed = 'Kalan borç ${prefs.money(left * amount)}';
    final day = _day;
    if (day == null || left == 0) return owed;
    final next = occurrencesFrom(
      Schedule(frequency: Frequency.monthly, dayOfMonth: day, startDate: today),
      installmentFrom(
        today,
        day: day,
        settled: _settled(today),
        todayCounted: _todayCounted,
      ),
    ).first;
    return '$owed · sıradaki taksit ${shortDate(next, today: today)}';
  }

  Future<void> _save(PaymentRef? payment) async {
    if (_saving) return;
    final name = _name.text.trim();
    final amount = _installment;
    final total = _totalCount;
    final paid = _paidCount;
    final written = _editing?.writtenCount ?? 0;
    setState(() {
      _nameError = name.isEmpty ? 'Bir ad ver.' : null;
      _amountError = amount == null ? 'Tutarı 1.250,50 gibi yaz.' : null;
      _totalError = total == null ? '1 ile 360 arasında bir sayı yaz.' : null;
      _paidError = paid == null
          ? '0 ile 360 arasında bir sayı yaz.'
          : total == null
          ? null
          : paid < written
          ? '$written taksit zaten yazıldı, daha az olamaz.'
          : _editing == null && paid >= total
          ? 'Ödenen sayı toplamdan küçük olmalı.'
          : paid > total
          ? 'Ödenen sayı toplamı geçemez.'
          : null;
      _dayError = _day == null ? 'Ödeme gününü seç.' : null;
      _paymentError = payment == null ? 'Neyle ödendiğini seç.' : null;
    });
    if ([
      _nameError,
      _amountError,
      _totalError,
      _paidError,
      _dayError,
      _paymentError,
    ].any((e) => e != null)) {
      Haptics.play(Haptic.error);
      return;
    }

    setState(() => _saving = true);
    final repo = ref.read(debtsRepoProvider);
    final toast = ref.read(toastProvider.notifier);
    final sheet = SheetController.of(context);
    final editing = _editing;
    final draft = LoanDraft(
      name: name,
      bankName: _bank.text.trim(),
      installmentKurus: amount!,
      totalCount: total!,
      paidCount: paid!,
      paymentDay: _day!,
      payment: payment!,
      todayCounted: _todayCounted,
      writtenSeen: editing?.writtenCount,
    );
    try {
      if (editing == null) {
        final id = await repo.addLoan(draft);
        undoToast(toast, '$name kaydedildi', () => repo.undoAddLoan(id));
      } else {
        final wrote = await repo.updateLoan(editing.loan.id, draft);
        undoToast(
          toast,
          '$name kaydedildi',
          () => repo.restoreLoan(editing.loan, editing.rule, remove: wrote),
        );
      }
      // The user may have closed the sheet while it saved.
      if (mounted) sheet.close();
    } catch (_) {
      if (mounted) setState(() => _saving = false);
      failedToast(toast);
    }
  }

  Future<void> _remove(LoanView editing) async {
    if (_saving) return;
    setState(() => _saving = true);
    final repo = ref.read(debtsRepoProvider);
    final toast = ref.read(toastProvider.notifier);
    final sheet = SheetController.of(context);
    final loan = editing.loan;
    try {
      await repo.removeLoan(loan.id);
      undoToast(
        toast,
        '${loan.name} kaldırıldı',
        () => repo.undoRemoveLoan(loan.id),
        haptic: Haptic.warning,
      );
      if (mounted) sheet.close();
    } catch (_) {
      if (mounted) setState(() => _saving = false);
      failedToast(toast);
    }
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(prefsProvider);
    final today = ref.watch(todayProvider);
    final wallet = ref.watch(walletProvider).value;
    final c = context.colors;
    final payment = wallet == null ? null : _resolvePayment(wallet);
    final summary = _summary(today, prefs);
    final editing = _editing;
    final label = Theme.of(context).textTheme.bodySmall!
        .copyWith(color: c.muted);
    Widget error(String text) =>
        Text(text, style: walletText(context, 12, color: c.danger));

    final fields = <Widget>[
      MTextField(
        label: 'Ad',
        hint: 'İhtiyaç kredisi',
        controller: _name,
        maxLength: 40,
        errorText: _nameError,
      ),
      MTextField(
        label: 'Banka, isteğe bağlı',
        controller: _bank,
        maxLength: 40,
      ),
      MTextField(
        label: 'Aylık taksit (₺)',
        controller: _amount,
        hint: amountHint(editing?.loan.installmentKurus, _prefs, null),
        keyboardType: _amountKeys,
        errorText: _amountError,
      ),
      MTextField(
        label: 'Toplam taksit sayısı',
        controller: _total,
        keyboardType: TextInputType.number,
        maxLength: 3,
        errorText: _totalError,
      ),
      MTextField(
        label: 'Ödenen taksit sayısı',
        controller: _paid,
        hint: '0',
        keyboardType: TextInputType.number,
        maxLength: 3,
        errorText: _paidError,
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Ödeme günü', style: label),
          const SizedBox(height: 6),
          DayGrid(
            selected: _day,
            onPick: (day) => setState(() {
              _day = day;
              _dayError = null;
            }),
          ),
          if (_dayError case final text?) error(text),
        ],
      ),
    ];

    return SubmitOnEnter(
      onSubmit: _saving ? null : () => _save(payment),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final f in fields)
            Padding(padding: _side.copyWith(bottom: 12), child: f),
          Padding(
            padding: _side,
            child: Text('Neyle ödenir', style: label),
          ),
          if (wallet != null)
            PaymentStrip(
              cards: wallet.cards,
              accounts: wallet.accounts,
              selected: payment,
              prefs: prefs,
              onSelect: (value) => setState(() {
                _payment = value;
                _paymentError = null;
              }),
            ),
          if (_paymentError case final text?)
            Padding(padding: _side, child: error(text)),
          const SizedBox(height: 12),
          if (_asksToday(today))
            Padding(
              padding: _side.copyWith(bottom: 12),
              child: MCard(
                padding: EdgeInsets.zero,
                child: MSwitchRow(
                  label: 'Bugünkü taksit ödenen sayısında',
                  value: _todayCounted,
                  onChanged: (value) => setState(() => _todayCounted = value),
                ),
              ),
            ),
          if (summary != null)
            Padding(
              padding: _side.copyWith(bottom: 4),
              child: Text(
                summary,
                style: walletText(context, 14, weight: FontWeight.w600),
              ),
            ),
          const Padding(
            padding: _side,
            child: FormNote(
              'Her ay taksit gider olarak kendiliğinden yazılır. '
              'Faiz hesaplanmaz.',
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: _side,
            child: MButton(
              label: 'Kaydet',
              onPressed: _saving ? null : () => _save(payment),
            ),
          ),
          if (editing != null) ...[
            const SizedBox(height: 10),
            Padding(
              padding: _side,
              child: MButton(
                label: 'Krediyi kaldır',
                kind: MButtonKind.danger,
                onPressed: _saving ? null : () => _remove(editing),
              ),
            ),
            const SizedBox(height: 6),
            const Padding(
              padding: _side,
              child: FormNote('Yazılmış taksitler listede kalır.'),
            ),
          ],
        ],
      ),
    );
  }
}
