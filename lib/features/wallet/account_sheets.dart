import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../app/today.dart';
import '../../core/format/money.dart';
import '../../data/repos/accounts_repo.dart';
import '../../data/sync/user_edits.dart';
import '../../design/design.dart';
import '../../domain/year_month.dart';
import '../ledger/ledger_model.dart';
import '../ledger/move_detail.dart';
import '../ledger/move_row.dart';
import '../ledger/transfer_sheet.dart';
import 'wallet_model.dart';
import 'wallet_ui.dart';
import '../../l10n/l10n.dart';

enum AccountFormMode { create, edit, balance }

/// An account's details: balance, overdraft and what can be done with it.
SheetPage accountDetailPage(String accountId) {
  return SheetPage(
    titleOf: (l10n) => l10n.accountTitle,
    placement: SheetPlacement.panel,
    builder: (_) => _AccountDetail(accountId),
  );
}

class _AccountDetail extends ConsumerWidget {
  const _AccountDetail(this.id);

  final String id;

  Future<void> _archive(
    BuildContext context,
    WidgetRef ref,
    AccountView v,
  ) async {
    final repo = ref.read(accountsRepoProvider);
    final toast = ref.read(toastProvider.notifier);
    final l10n = context.l10n;
    SheetController.of(context).close();
    try {
      final previous = await repo.archive(id);
      undoToast(
        toast,
        l10n.accountArchived(v.account.name),
        () => repo.restore(v.account, defaultPayment: previous),
        haptic: Haptic.warning,
      );
    } catch (_) {
      failedToast(toast);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wallet = ref.watch(walletProvider).value;
    final v = wallet?.accounts.where((a) => a.account.id == id).firstOrNull;
    if (v == null) return const SizedBox.shrink();
    final prefs = ref.watch(prefsProvider);
    final today = ref.watch(todayProvider);
    final ledger = ref.watch(monthLedgerProvider(YearMonth.of(today))).value;
    final accountMoves = [
      for (final m in ledger?.moves ?? const <MoveView>[])
        if (m.move.accountId == id || m.move.toAccountId == id) m,
    ];
    final c = context.colors;
    final limit = v.account.overdraftLimitKurus ?? 0;
    final inOverdraft = v.balanceKurus < 0 && limit > 0;
    final leftInOverdraft = limit - v.overdraftUsedKurus;
    final sheet = SheetController.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          v.account.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: walletText(context, 15, weight: FontWeight.w600),
        ),
        if ((v.account.bankName ?? '').isNotEmpty)
          Text(
            v.account.bankName!,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: walletText(context, 13, color: c.muted),
          ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            prefs.money(v.balanceKurus),
            style: walletText(
              context,
              32,
              weight: FontWeight.w600,
              color: v.balanceKurus < 0 ? c.danger : null,
            ),
          ),
        ),
        if (inOverdraft) ...[
          const SizedBox(height: 10),
          ShareBar(share: v.overdraftShare, color: c.dangerBar, height: 6),
          const SizedBox(height: 6),
          Text(
            leftInOverdraft >= 0
                ? context.l10n.accountOverdraftUse(
                    prefs.money(v.overdraftUsedKurus),
                    prefs.money(leftInOverdraft),
                  )
                : context.l10n.accountOverdraftOver(
                    prefs.money(-leftInOverdraft),
                  ),
            style: walletText(context, 13, color: c.danger),
          ),
        ],
        const SizedBox(height: 16),
        if (wallet!.accounts.length >= 2)
          Row(
            children: [
              Expanded(
                child: MButton(
                  label: context.l10n.transferTitle,
                  kind: MButtonKind.outline,
                  onPressed: () => sheet.push(transferPage(fromId: id)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: MButton(
                  label: context.l10n.accountFixBalance,
                  kind: MButtonKind.soft,
                  onPressed: () => sheet.push(
                    accountFormPage(AccountFormMode.balance, account: v),
                  ),
                ),
              ),
            ],
          )
        else
          MButton(
            label: context.l10n.accountFixBalance,
            kind: MButtonKind.soft,
            onPressed: () => sheet.push(
              accountFormPage(AccountFormMode.balance, account: v),
            ),
          ),
        const SizedBox(height: 18),
        Text(
          context.l10n.thisMonth,
          style: walletText(context, 15, weight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        if (accountMoves.isNotEmpty)
          MoveList([
            for (final m in accountMoves)
              MoveRow(
                view: m,
                sub:
                    '${context.l10n.relativeDay(m.move.date, today: today)} · ${m.meta}',
                forAccount: id,
                onTap: () => sheet.push(moveDetailPage(m.move.id)),
              ),
          ])
        else if (ledger != null)
          MCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Text(
              context.l10n.accountNoMoves,
              style: walletText(context, 13, color: c.muted),
            ),
          ),
        const SizedBox(height: 12),
        MButton(
          label: context.l10n.accountEdit,
          kind: MButtonKind.outline,
          onPressed: () =>
              sheet.push(accountFormPage(AccountFormMode.edit, account: v)),
        ),
        if (!v.isCash) ...[
          const SizedBox(height: 10),
          MButton(
            label: context.l10n.accountArchive,
            kind: MButtonKind.danger,
            onPressed: () => _archive(context, ref, v),
          ),
        ],
      ],
    );
  }
}

/// Adding an account, editing it, or fixing its balance.
SheetPage accountFormPage(AccountFormMode mode, {AccountView? account}) =>
    SheetPage(
      titleOf: (l10n) => switch (mode) {
        AccountFormMode.create => l10n.accountNew,
        AccountFormMode.edit => l10n.accountEdit,
        AccountFormMode.balance => l10n.accountFixBalance,
      },
      builder: (_) => _AccountForm(mode, account),
    );

class _AccountForm extends ConsumerStatefulWidget {
  const _AccountForm(this.mode, this.account);

  final AccountFormMode mode;
  final AccountView? account;

  @override
  ConsumerState<_AccountForm> createState() => _AccountFormState();
}

class _AccountFormState extends ConsumerState<_AccountForm> {
  late final _name = TextEditingController(text: widget.account?.account.name);
  late final _bank = TextEditingController(
    text: widget.account?.account.bankName,
  );
  // Read in initState: controllers may first be touched in dispose.
  late final AppPrefs _prefs;
  late final int? _currentBalance = widget.mode == AccountFormMode.balance
      ? widget.account!.balanceKurus
      : null;
  late final int? _currentLimit = widget.account?.account.overdraftLimitKurus;
  late final _balance = TextEditingController(
    text: amountPrefill(_currentBalance, _prefs),
  );
  late final _limit = TextEditingController(
    text: amountPrefill(_currentLimit, _prefs),
  );

  String? _nameError, _balanceError, _limitError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _prefs = ref.read(prefsProvider);
  }

  AccountFormMode get mode => widget.mode;
  bool get _isCash => widget.account?.isCash ?? false;

  @override
  void dispose() {
    for (final c in [_name, _bank, _balance, _limit]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final name = _name.text.trim();
    final bank = _bank.text.trim();
    final (balance, balanceOk) = readAmount(
      _balance.text,
      blank: blankMeans(_currentBalance, _prefs, 0),
    );
    final (limit, limitOk) = readAmount(
      _limit.text,
      blank: blankMeans(_currentLimit, _prefs, null),
    );
    setState(() {
      _nameError = mode != AccountFormMode.balance && name.isEmpty
          ? context.l10n.errorAccountName
          : null;
      _balanceError = mode != AccountFormMode.edit && !balanceOk
          ? context.l10n.errorAmountExample(moneyInput(125050, _prefs.numerals))
          : null;
      _limitError = !limitOk
          ? context.l10n.errorAmountExample(moneyInput(125050, _prefs.numerals))
          : (limit ?? 0) < 0
          ? context.l10n.errorNegativeLimit
          : null;
    });
    if ([_nameError, _balanceError, _limitError].any((e) => e != null)) {
      Haptics.play(Haptic.error);
    }
    if (_nameError != null || _balanceError != null || _limitError != null) {
      return;
    }

    setState(() => _saving = true);
    final repo = ref.read(accountsRepoProvider);
    final toast = ref.read(toastProvider.notifier);
    final l10n = context.l10n;
    final edits = ref.read(userEditsProvider);
    final sheet = SheetController.of(context);
    final before = widget.account?.account;
    final cleanLimit = limit == 0 ? null : limit;
    try {
      switch (mode) {
        case AccountFormMode.create:
          final id = await repo.add(
            name: name,
            bankName: bank.isEmpty ? null : bank,
            balanceKurus: balance!,
            overdraftLimitKurus: cleanLimit,
          );
          undoToast(toast, l10n.accountAdded, () => repo.remove(id));
        case AccountFormMode.edit:
          await edits.over(
            [before!],
            () => repo.update(
              before.id,
              name: name,
              bankName: _isCash ? null : (bank.isEmpty ? null : bank),
              overdraftLimitKurus: _isCash ? null : cleanLimit,
            ),
          );
          undoToast(toast, l10n.accountUpdated, () => repo.restore(before));
        case AccountFormMode.balance:
          await edits.over([
            before!,
          ], () => repo.correctBalance(before.id, balance!));
          undoToast(
            toast,
            l10n.accountBalanceFixed(before.name),
            () => repo.restore(before),
          );
      }
      // The user may have closed the sheet while it saved.
      if (mounted) sheet.close();
    } catch (_) {
      if (mounted) setState(() => _saving = false);
      failedToast(toast);
    }
  }

  @override
  Widget build(BuildContext context) {
    const amount = TextInputType.numberWithOptions(signed: true, decimal: true);
    final full = mode != AccountFormMode.balance;
    final fields = <Widget>[
      if (full)
        MTextField(
          label: context.l10n.accountNameLabel,
          controller: _name,
          maxLength: 40,
          errorText: _nameError,
          autofocus: mode == AccountFormMode.create,
        ),
      if (full && !_isCash)
        MTextField(
          label: context.l10n.accountBankLabel,
          controller: _bank,
          maxLength: 60,
          hint: context.l10n.accountBankHint,
        ),
      if (mode != AccountFormMode.edit)
        MTextField(
          label: mode == AccountFormMode.balance
              ? context.l10n.accountBalanceNow(widget.account!.account.name)
              : context.l10n.accountBalanceLabel,
          controller: _balance,
          hint: amountHint(_currentBalance, _prefs, '0'),
          keyboardType: amount,
          errorText: _balanceError,
          autofocus: mode == AccountFormMode.balance,
        ),
      if (full && !_isCash)
        MTextField(
          label: context.l10n.accountOverdraftLabel,
          controller: _limit,
          hint: amountHint(
            _currentLimit,
            _prefs,
            context.l10n.accountOverdraftNone,
          ),
          keyboardType: amount,
          errorText: _limitError,
        ),
      FormNote(switch (mode) {
        AccountFormMode.create => context.l10n.accountNoteCreate,
        AccountFormMode.edit => context.l10n.accountNoteEdit,
        AccountFormMode.balance => context.l10n.accountNoteBalance,
      }),
      MButton(
        label: mode == AccountFormMode.create
            ? context.l10n.accountAddButton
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
