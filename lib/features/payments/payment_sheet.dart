import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../app/today.dart';
import '../../core/format/dates.dart';
import '../../data/db/database.dart';
import '../../data/db/providers.dart';
import '../../data/repos/moves_repo.dart';
import '../../data/sync/user_edits.dart';
import '../../design/design.dart';
import '../../domain/opening.dart';
import '../debts/debts_model.dart';
import '../ledger/calendar.dart';
import '../ledger/entry_parts.dart';
import '../wallet/wallet_model.dart';
import '../wallet/wallet_ui.dart';
import 'amount_parts.dart';
import '../../l10n/l10n.dart';

/// A payment to a card, or [editing] one.
SheetPage cardPaymentPage(String cardId, {Movement? editing}) => SheetPage(
  titleOf: (l10n) => editing == null ? l10n.payCardTitle : l10n.payEditTitle,
  padded: false,
  builder: (_) => _Payment(cardId: cardId, editing: editing),
);

/// A payment of a personal debt, or [editing] one.
SheetPage debtPaymentPage(String debtId, {Movement? editing}) => SheetPage(
  titleOf: (l10n) => editing == null ? l10n.payDebtTitle : l10n.payEditTitle,
  padded: false,
  builder: (_) => _Payment(debtId: debtId, editing: editing),
);

void openCardPayment(BuildContext context, String cardId) =>
    showMelfiSheet<void>(context, cardPaymentPage(cardId));

void openDebtPayment(BuildContext context, String debtId) =>
    showMelfiSheet<void>(context, debtPaymentPage(debtId));

/// What the payment is for, with figures that leave an edited payment out.
class _Target {
  const _Target({
    required this.line,
    required this.presets,
    required this.start,
    required this.rows,
    required this.draft,
    this.warning,
  });

  final String line;

  /// Label and amount of each ready choice.
  final List<(String, int)> presets;
  final int? start;
  final List<(String, String)> Function(int amount, DateTime date) rows;
  final Draft Function(String accountId, int amount, DateTime date) draft;
  final String? Function(int amount)? warning;
}

class _Payment extends ConsumerStatefulWidget {
  const _Payment({this.cardId, this.debtId, this.editing});

  final String? cardId;
  final String? debtId;
  final Movement? editing;

  @override
  ConsumerState<_Payment> createState() => _PaymentState();
}

class _PaymentState extends ConsumerState<_Payment> {
  TypedAmount? _amount;
  String? _accountId;
  DateTime? _date;
  bool _calendarOpen = false;
  bool _saving = false;

  /// What the sheet showed when saving began: the saved payment must not be
  /// counted a second time while the sheet leaves.
  Wallet? _heldWallet;
  DebtsView? _heldDebts;

  Movement? get _old => widget.editing;

  _Target? _card(Wallet wallet, AppPrefs prefs, DateTime today) {
    final v = wallet.cards.where((c) => c.card.id == widget.cardId).firstOrNull;
    if (v == null) return null;
    final card = v.card;
    final old = _old;
    final oldHere =
        old != null && old.cardId == card.id && !old.date.isAfter(today);
    final oldInDebt =
        oldHere &&
        countsAfterOpening(
          date: old.date,
          createdAt: old.createdAt,
          openingAt: card.openingAt,
        );
    final debt = v.debtKurus + (oldInDebt ? old.amountKurus : 0);
    final cut = v.due.cut;
    final oldInStatement = oldHere && !old.date.isBefore(cut);
    final paid = v.due.paidKurus - (oldInStatement ? old.amountKurus : 0);
    final statement = v.due.statementKurus;
    final remaining = statement == null ? null : math.max(0, statement - paid);
    final createdAt = old?.createdAt ?? ref.read(clockProvider)();
    final owed = debt < 0
        ? context.l10n.payOverpaid(prefs.money(-debt))
        : context.l10n.payDebt(prefs.money(debt));

    return _Target(
      line: [
        card.last4 == null ? card.name : '${card.name} ••${card.last4}',
        owed,
      ].join(' · '),
      presets: [
        if (remaining != null && remaining > 0)
          (context.l10n.payPresetStatement, remaining),
        if (debt > 0) (context.l10n.payPresetAll, debt),
      ],
      start:
          old?.amountKurus ??
          (remaining != null && remaining > 0
              ? remaining
              : debt > 0
              ? debt
              : null),
      rows: (amount, date) {
        final counts = countsAfterOpening(
          date: date,
          createdAt: createdAt,
          openingAt: card.openingAt,
        );
        final after = debt - (counts ? amount : 0);
        return [
          after < 0
              ? (context.l10n.payWillOverpay, prefs.money(-after))
              : (context.l10n.payRemainingAfter, prefs.money(after)),
          if (remaining != null)
            (
              context.l10n.payStatementAfter,
              prefs.money(
                math.max(0, remaining - (date.isBefore(cut) ? 0 : amount)),
              ),
            ),
        ];
      },
      draft: (accountId, amount, date) => CardPaymentDraft(
        accountId: accountId,
        cardId: card.id,
        amountKurus: amount,
        date: date,
      ),
    );
  }

  _Target? _debt(DebtsView debts, AppPrefs prefs) {
    final v = debts.debts.where((d) => d.debt.id == widget.debtId).firstOrNull;
    if (v == null) return null;
    final old = _old;
    final left =
        v.leftKurus +
        (old != null && old.personalDebtId == v.debt.id ? old.amountKurus : 0);

    return _Target(
      line: context.l10n.payPersonLeft(v.debt.personName, prefs.money(left)),
      presets: [if (left > 0) (context.l10n.payPresetFull, left)],
      start: old?.amountKurus,
      rows: (amount, date) => [
        (
          context.l10n.payRemainingAfter,
          prefs.money(math.max(0, left - amount)),
        ),
      ],
      draft: (accountId, amount, date) => DebtPaymentDraft(
        accountId: accountId,
        debtId: v.debt.id,
        amountKurus: amount,
        date: date,
      ),
      warning: (amount) => amount > left ? context.l10n.payTooMuch : null,
    );
  }

  /// The chosen account, else the edited one, else the first bank account.
  AccountView? _account(List<AccountView> accounts) {
    final wanted = _accountId ?? _old?.accountId;
    return accounts.where((a) => a.account.id == wanted).firstOrNull ??
        accounts.where((a) => !a.isCash).firstOrNull ??
        accounts.firstOrNull;
  }

  /// [account]'s balance once [amount] leaves it on [date].
  int _balanceAfter(AccountView account, int amount, DateTime date) {
    final old = _old;
    final opening = account.account.openingAt;
    var balance = account.balanceKurus;
    if (old != null &&
        old.accountId == account.account.id &&
        countsAfterOpening(
          date: old.date,
          createdAt: old.createdAt,
          openingAt: opening,
        )) {
      balance += old.amountKurus;
    }
    final counts = countsAfterOpening(
      date: date,
      createdAt: old?.createdAt ?? ref.read(clockProvider)(),
      openingAt: opening,
    );
    return counts ? balance - amount : balance;
  }

  Future<void> _save(Draft draft, int amount) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _heldWallet = ref.read(walletProvider).value;
      _heldDebts = widget.debtId == null ? null : ref.read(debtsProvider).value;
    });
    final repo = ref.read(movesRepoProvider);
    final edits = ref.read(userEditsProvider);
    final toast = ref.read(toastProvider.notifier);
    final l10n = context.l10n;
    final prefs = ref.read(prefsProvider);
    final sheet = SheetController.of(context);
    final old = _old;
    try {
      if (old == null) {
        final added = await repo.add(draft);
        undoToast(
          toast,
          l10n.paySaved(prefs.money(amount)),
          () => repo.remove(added),
        );
      } else {
        final before = MoveRef(old.id);
        final edit = await edits.over([old], () => repo.replace(before, draft));
        undoToast(toast, l10n.entryChangeSaved, () => repo.undoReplace(edit));
      }
      if (mounted) sheet.close();
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _heldWallet = null;
          _heldDebts = null;
        });
      }
      failedToast(toast);
    }
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(prefsProvider);
    final today = ref.watch(todayProvider);
    final liveWallet = ref.watch(walletProvider).value;
    final liveDebts = widget.debtId == null
        ? null
        : ref.watch(debtsProvider).value;
    final wallet = _heldWallet ?? liveWallet;
    final debts = _heldDebts ?? liveDebts;
    if (wallet == null) return const SizedBox.shrink();
    final target = widget.cardId != null
        ? _card(wallet, prefs, today)
        : debts == null
        ? null
        : _debt(debts, prefs);
    final account = _account(wallet.accounts);
    if (target == null || account == null) return const SizedBox.shrink();

    final typed = _amount ??= TypedAmount(target.start);
    final amount = typed.kurus;
    final old = _old;
    final date = _date ?? (old != null ? dateOnly(old.date) : today);
    final warning = target.warning?.call(amount);
    final canSave = !_saving && amount > 0 && warning == null;
    final c = context.colors;

    return SubmitOnEnter(
      onSubmit: canSave
          ? () => _save(target.draft(account.account.id, amount, date), amount)
          : null,
      child: AmountSheet(
        line: target.line,
        display: typed.display(hidden: prefs.hideAmounts),
        empty: typed.isEmpty,
        onKey: (key) =>
            setState(() => typed.press(key, hidden: prefs.hideAmounts)),
        chips: [
          for (final (label, value) in target.presets)
            PickChip(
              label: label,
              selected: !typed.isEmpty && amount == value,
              onTap: () => setState(() => typed.set(value)),
            ),
        ],
        choices: [
          // The day shares the label's line so the button stays on screen.
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 2),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    context.l10n.payFrom,
                    style: walletText(context, 12, color: c.muted),
                  ),
                ),
                const SizedBox(width: 8),
                DateButton(
                  label: context.l10n.relativeDay(date, today: today),
                  onTap: () => setState(() => _calendarOpen = !_calendarOpen),
                ),
              ],
            ),
          ),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [
              for (final a in wallet.accounts)
                PickChip(
                  label: a.account.name,
                  selected: a.account.id == account.account.id,
                  onTap: () => setState(() => _accountId = a.account.id),
                ),
            ],
          ),
        ],
        rows: [
          ...target.rows(amount, date),
          (
            context.l10n.payAccountAfter(account.account.name),
            prefs.money(_balanceAfter(account, amount, date)),
          ),
        ],
        warning: warning,
        calendarOpen: _calendarOpen,
        calendar: MonthCalendar(
          selected: date,
          today: today,
          onPick: (day) => setState(() {
            _date = day;
            _calendarOpen = false;
          }),
        ),
        button: MButton(
          label: context.l10n.payDone,
          onPressed: canSave
              ? () => _save(
                  target.draft(account.account.id, amount, date),
                  amount,
                )
              : null,
        ),
      ),
    );
  }
}
