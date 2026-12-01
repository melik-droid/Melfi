import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../app/today.dart';
import '../../core/format/dates.dart';
import '../../data/repos/debts_repo.dart';
import '../../design/design.dart';
import '../ledger/ledger_model.dart';
import '../ledger/move_detail.dart';
import '../ledger/move_row.dart';
import '../wallet/wallet_ui.dart';
import 'debts_model.dart';
import 'loan_form.dart';

/// Adds a loan or a personal debt.
SheetPage newDebtPage() => SheetPage(
  title: 'Yeni borç',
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
          semanticLabel: 'Borç türü',
          segments: const [
            MSegment(false, 'Kredi'),
            MSegment(true, 'Şahsi borç'),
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
      _nameError = name.isEmpty ? 'Bir ad yaz.' : null;
      _totalError = totalGood ? null : 'Tutarı 1.250,50 gibi yaz.';
      _paidError = !paidOk || paid! < 0
          ? 'Tutarı 1.250,50 gibi yaz.'
          : paid < _recorded
          ? 'Kayıtlı ödemeler ${_prefs.money(_recorded)}; daha az olamaz.'
          : totalGood && paid > total
          ? 'Ödenen toplamdan fazla olamaz.'
          : null;
    });
    if ([_nameError, _totalError, _paidError].any((e) => e != null)) {
      Haptics.play(Haptic.error);
      return;
    }

    setState(() => _saving = true);
    final repo = ref.read(debtsRepoProvider);
    final toast = ref.read(toastProvider.notifier);
    final sheet = SheetController.of(context);
    final before = _editing?.debt;
    try {
      if (before == null) {
        final id = await repo.addDebt(
          personName: name,
          totalKurus: total!,
          paidKurus: paid!,
        );
        undoToast(toast, '$name kaydedildi', () => repo.removeDebt(id));
      } else {
        await repo.updateDebt(
          before.id,
          personName: name,
          totalKurus: total!,
          // Stored apart from the recorded payments, which count themselves.
          paidKurus: paid! - _recorded,
        );
        undoToast(toast, '$name kaydedildi', () => repo.restoreDebt(before));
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
    final toast = ref.read(toastProvider.notifier);
    final sheet = SheetController.of(context);
    final debt = editing.debt;
    try {
      await repo.removeDebt(debt.id);
      undoToast(
        toast,
        '${debt.personName} kaldırıldı',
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
        label: 'Kime borçlusun?',
        controller: _name,
        maxLength: 40,
        errorText: _nameError,
      ),
      MTextField(
        label: 'Toplam borç (₺)',
        controller: _total,
        hint: amountHint(editing?.debt.totalKurus, _prefs, null),
        keyboardType: _amountKeys,
        errorText: _totalError,
      ),
      MTextField(
        label: 'Şimdiye kadar ödenen, isteğe bağlı (₺)',
        controller: _paid,
        hint: amountHint(_paidSoFar, _prefs, '0'),
        keyboardType: _amountKeys,
        errorText: _paidError,
      ),
      const FormNote(
        'Borç alırken para hesabına girdiyse Cüzdan’da '
        '“Bakiyeyi düzelt”i kullan.',
      ),
      MButton(label: 'Kaydet', onPressed: _saving ? null : _save),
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
                label: 'Borcu kaldır',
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
          'Ödemeler',
          style: walletText(context, 15, weight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        MoveList([
          for (final m in debt.payments)
            MoveRow(
              view: moveView(m, lookup),
              sub: relativeDay(m.date, today: today),
              onTap: () => sheet.push(moveDetailPage(m.id)),
            ),
        ]),
      ],
    );
  }
}
