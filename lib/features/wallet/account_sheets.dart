import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../app/today.dart';
import '../../core/format/dates.dart';
import '../../data/repos/accounts_repo.dart';
import '../../design/design.dart';
import '../../domain/year_month.dart';
import '../ledger/ledger_model.dart';
import '../ledger/move_detail.dart';
import '../ledger/move_row.dart';
import '../ledger/transfer_sheet.dart';
import 'wallet_model.dart';
import 'wallet_ui.dart';

enum AccountFormMode { create, edit, balance }

/// An account's details: balance, overdraft and what can be done with it.
SheetPage accountDetailPage(String accountId) {
  return SheetPage(
    title: 'Hesap',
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
    SheetController.of(context).close();
    try {
      final previous = await repo.archive(id);
      undoToast(
        toast,
        '${v.account.name} arşivlendi',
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
                ? 'Ek hesap: ${prefs.money(v.overdraftUsedKurus)} kullanımda, '
                      '${prefs.money(leftInOverdraft)} kaldı'
                : 'Ek hesap limiti ${prefs.money(-leftInOverdraft)} aşıldı',
            style: walletText(context, 13, color: c.danger),
          ),
        ],
        const SizedBox(height: 16),
        if (wallet!.accounts.length >= 2)
          Row(
            children: [
              Expanded(
                child: MButton(
                  label: 'Aktar',
                  kind: MButtonKind.outline,
                  onPressed: () => sheet.push(transferPage(fromId: id)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: MButton(
                  label: 'Bakiyeyi düzelt',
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
            label: 'Bakiyeyi düzelt',
            kind: MButtonKind.soft,
            onPressed: () => sheet.push(
              accountFormPage(AccountFormMode.balance, account: v),
            ),
          ),
        const SizedBox(height: 18),
        Text('Bu ay', style: walletText(context, 15, weight: FontWeight.w600)),
        const SizedBox(height: 8),
        if (accountMoves.isNotEmpty)
          MoveList([
            for (final m in accountMoves)
              MoveRow(
                view: m,
                sub: '${relativeDay(m.move.date, today: today)} · ${m.meta}',
                forAccount: id,
                onTap: () => sheet.push(moveDetailPage(m.move.id)),
              ),
          ])
        else if (ledger != null)
          MCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Text(
              'Bu ay bu hesaptan hareket yok.',
              style: walletText(context, 13, color: c.muted),
            ),
          ),
        const SizedBox(height: 12),
        MButton(
          label: 'Hesabı düzenle',
          kind: MButtonKind.outline,
          onPressed: () =>
              sheet.push(accountFormPage(AccountFormMode.edit, account: v)),
        ),
        if (!v.isCash) ...[
          const SizedBox(height: 10),
          MButton(
            label: 'Hesabı arşivle',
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
      title: switch (mode) {
        AccountFormMode.create => 'Yeni hesap',
        AccountFormMode.edit => 'Hesabı düzenle',
        AccountFormMode.balance => 'Bakiyeyi düzelt',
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
          ? 'Hesap adını yaz.'
          : null;
      _balanceError = mode != AccountFormMode.edit && !balanceOk
          ? 'Tutarı 1.250,50 gibi yaz.'
          : null;
      _limitError = !limitOk
          ? 'Tutarı 1.250,50 gibi yaz.'
          : (limit ?? 0) < 0
          ? 'Limit eksi olamaz.'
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
          undoToast(toast, 'Hesap eklendi', () => repo.remove(id));
        case AccountFormMode.edit:
          await repo.update(
            before!.id,
            name: name,
            bankName: _isCash ? null : (bank.isEmpty ? null : bank),
            overdraftLimitKurus: _isCash ? null : cleanLimit,
          );
          undoToast(toast, 'Hesap güncellendi', () => repo.restore(before));
        case AccountFormMode.balance:
          await repo.correctBalance(before!.id, balance!);
          undoToast(
            toast,
            '${before.name} bakiyesi düzeltildi',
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
          label: 'Hesap adı',
          controller: _name,
          maxLength: 40,
          errorText: _nameError,
          autofocus: mode == AccountFormMode.create,
        ),
      if (full && !_isCash)
        MTextField(
          label: 'Banka ve hesap türü',
          controller: _bank,
          maxLength: 60,
          hint: 'Örneğin Garanti BBVA vadesiz',
        ),
      if (mode != AccountFormMode.edit)
        MTextField(
          label: mode == AccountFormMode.balance
              ? '${widget.account!.account.name} hesabında şu an ne var? (₺)'
              : 'Güncel bakiye (₺)',
          controller: _balance,
          hint: amountHint(_currentBalance, _prefs, '0'),
          keyboardType: amount,
          errorText: _balanceError,
          autofocus: mode == AccountFormMode.balance,
        ),
      if (full && !_isCash)
        MTextField(
          label: 'Ek hesap limiti, isteğe bağlı (₺)',
          controller: _limit,
          hint: amountHint(_currentLimit, _prefs, 'Ek hesap yok'),
          keyboardType: amount,
          errorText: _limitError,
        ),
      FormNote(switch (mode) {
        AccountFormMode.create =>
          'Bu bakiye şu ana kadarki her şeyi kapsar. '
              'Eski tarihli kayıtlar onu değiştirmez.',
        AccountFormMode.edit => 'Bakiye için “Bakiyeyi düzelt”i kullan.',
        AccountFormMode.balance =>
          'Yazdığın tutar şu anki bakiye olur. Eski kayıtlar listede kalır.',
      }),
      MButton(
        label: mode == AccountFormMode.create ? 'Hesabı ekle' : 'Kaydet',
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
