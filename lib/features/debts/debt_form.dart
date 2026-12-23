import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../app/today.dart';
import '../../core/format/money.dart';
import '../../data/repos/debts_repo.dart';
import '../../data/sync/user_edits.dart';
import '../../design/design.dart';
import '../ledger/ledger_model.dart';
import '../ledger/move_detail.dart';
import '../ledger/move_row.dart';
import '../wallet/wallet_ui.dart';
import 'debts_model.dart';
import 'loan_form.dart';
import '../../l10n/l10n.dart';

/// Adds a loan or a personal debt.
SheetPage newDebtPage() => SheetPage(
  titleOf: (l10n) => l10n.debtNew,
  padded: false,
  builder: (_) => const _NewDebt(),
);

/// A saved personal debt.
SheetPage debtFormPage(DebtView debt) => SheetPage(
  title: debt.debt.personName,
  padded: false,
  builder: (_) => _DebtForm(debt: debt),
);

const _side = EdgeInsets.symmetric(horizontal: 20);
const _amountKeys = TextInputType.numberWithOptions(decimal: true);

class _NewDebt extends StatefulWidget {
  const _NewDebt();

  @override
  State<_NewDebt> createState() => _NewDebtState();
}

class _NewDebtState extends State<_NewDebt> {
  bool _personal = false;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      Padding(
        padding: _side.copyWith(bottom: 14),
        child: MSegmented<bool>(
          semanticLabel: context.l10n.debtKind,
          segments: [
            MSegment(false, context.l10n.debtKindLoan),
            MSegment(true, context.l10n.debtKindPersonal),
          ],
          value: _personal,
          onChanged: (value) => setState(() => _personal = value),
        ),
      ),
      if (_personal) const _DebtForm() else const LoanForm(),
    ],
  );
}

class _DebtForm extends ConsumerStatefulWidget {
  const _DebtForm({this.debt});

  final DebtView? debt;

  @override
  ConsumerState<_DebtForm> createState() => _DebtFormState();
}

class _DebtFormState extends ConsumerState<_DebtForm> {
  DebtView? get _editing => widget.debt;

  // Read in initState: controllers may first be touched in dispose.
  late final AppPrefs _prefs;
  late final _name = TextEditingController(text: _editing?.debt.personName);
  late final _total = TextEditingController(
    text: amountPrefill(_editing?.debt.totalKurus, _prefs),
  );

  /// What was paid through the app.
  late final int _recorded =
      _editing?.payments.fold<int>(0, (sum, m) => sum + m.amountKurus) ?? 0;

  /// Everything paid so far, or null when nothing was.
  late final int? _paidSoFar = switch ((_editing?.debt.paidAtStartKurus ?? 0) +
      _recorded) {
    0 => null,
    final paid => paid,
  };
  late final _paid = TextEditingController(
    text: amountPrefill(_paidSoFar, _prefs),
  );

  String? _nameError, _totalError, _paidError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _prefs = ref.read(prefsProvider);
  }

  @override
  void dispose() {
    for (final c in [_name, _total, _paid]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final name = _name.text.trim();
    final (total, totalOk) = readAmount(
      _total.text,
      blank: blankMeans(_editing?.debt.totalKurus, _prefs, null),
    );
    final (paid, paidOk) = readAmount(
      _paid.text,
      blank: blankMeans(_paidSoFar, _prefs, 0),
    );
    final totalGood = totalOk && total != null && total > 0;
    setState(() {
      _nameError = name.isEmpty ? context.l10n.debtNameRequired : null;
      _totalError = totalGood
          ? null
          : context.l10n.errorAmountExample(
              moneyInput(125050, _prefs.numerals),
            );
      _paidError = !paidOk || paid! < 0
          ? context.l10n.errorAmountExample(moneyInput(125050, _prefs.numerals))
          : paid < _recorded
          ? context.l10n.debtRecordedMin(_prefs.money(_recorded))
          : totalGood && paid > total
          ? context.l10n.debtPaidTooMuch
          : null;
    });
    if ([_nameError, _totalError, _paidError].any((e) => e != null)) {
      Haptics.play(Haptic.error);
      return;
    }

    setState(() => _saving = true);
    final repo = ref.read(debtsRepoProvider);
    final edits = ref.read(userEditsProvider);
    final toast = ref.read(toastProvider.notifier);
    final l10n = context.l10n;
    final sheet = SheetController.of(context);
    final before = _editing?.debt;
    try {
      if (before == null) {
        final id = await repo.addDebt(
          personName: name,
          totalKurus: total!,
          paidKurus: paid!,
        );
        undoToast(toast, l10n.debtSaved(name), () => repo.removeDebt(id));
      } else {
        await edits.over(
          [before],
          () => repo.updateDebt(
            before.id,
            personName: name,
            totalKurus: total!,
            // Stored apart from the recorded payments, which count themselves.
            paidKurus: paid! - _recorded,
          ),
        );
        undoToast(toast, l10n.debtSaved(name), () => repo.restoreDebt(before));
      }
      // The user may have closed the sheet while it saved.
      if (mounted) sheet.close();
    } catch (_) {
      if (mounted) setState(() => _saving = false);
      failedToast(toast);
    }
  }

  Future<void> _remove(DebtView editing) async {
    if (_saving) return;
    setState(() => _saving = true);
    final repo = ref.read(debtsRepoProvider);
    final edits = ref.read(userEditsProvider);
    final toast = ref.read(toastProvider.notifier);
    final l10n = context.l10n;
    final sheet = SheetController.of(context);
    final debt = editing.debt;
    try {
      await edits.over([debt], () => repo.removeDebt(debt.id), revive: false);
      undoToast(
        toast,
        l10n.debtRemoved(debt.personName),
        () => repo.restoreDebt(debt),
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
    final editing = _editing;
    final fields = <Widget>[
      MTextField(
        label: context.l10n.debtWhoTo,
        controller: _name,
        maxLength: 40,
        errorText: _nameError,
      ),
      MTextField(
        label: context.l10n.debtTotal,
        controller: _total,
        hint: amountHint(editing?.debt.totalKurus, _prefs, null),
        keyboardType: _amountKeys,
        errorText: _totalError,
      ),
      MTextField(
        label: context.l10n.debtPaidSoFar,
        controller: _paid,
        hint: amountHint(_paidSoFar, _prefs, '0'),
        keyboardType: _amountKeys,
        errorText: _paidError,
      ),
      FormNote(context.l10n.debtBalanceNote),
      MButton(
        label: context.l10n.actionSave,
        onPressed: _saving ? null : _save,
      ),
    ];

    return SubmitOnEnter(
      onSubmit: _saving ? null : _save,
      child: Padding(
        padding: _side,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (i, f) in fields.indexed) ...[
              if (i > 0) const SizedBox(height: 12),
              f,
            ],
            if (editing != null) ...[
              if (editing.payments.isNotEmpty) _Payments(editing),
              const SizedBox(height: 16),
              MButton(
                label: context.l10n.debtRemove,
                kind: MButtonKind.danger,
                onPressed: _saving ? null : () => _remove(editing),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The payments made through Melfi; a row opens its detail.
class _Payments extends ConsumerWidget {
  const _Payments(this.debt);

  final DebtView debt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lookup = ref.watch(lookupProvider).value;
    if (lookup == null) return const SizedBox.shrink();
    final today = ref.watch(todayProvider);
    final sheet = SheetController.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 20),
        Text(
          context.l10n.debtPayments,
          style: walletText(context, 15, weight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        MoveList([
          for (final m in debt.payments)
            MoveRow(
              view: moveView(context.l10n, m, lookup),
              sub: context.l10n.relativeDay(m.date, today: today),
              onTap: () => sheet.push(moveDetailPage(m.id)),
            ),
        ]),
      ],
    );
  }
}
