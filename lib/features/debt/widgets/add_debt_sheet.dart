import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/database_provider.dart';
import '../../../core/financial_engine/debt_plan.dart';
import '../../../core/financial_engine/loan_engine.dart';
import '../../../core/utils/money.dart';
import '../../../design/design.dart';
import '../../home/home_providers.dart';
import '../card_form.dart';

/// Borç ekleme akışını dar ekranlarda alt sayfa, geniş ekranlarda (>= 840 px)
/// ortalanmış pencere olarak kök gezgin üzerinde açar.
///
/// İlk adımda borç türü seçilir (`Kart`, `Kredi`, `KMH`, `Kişisel borç`).
/// `Kart` seçilirse bu pencere kapatılıp [showCardForm] açılır.
Future<void> showAddDebtSheet(BuildContext context) {
  final isWide = MediaQuery.sizeOf(context).width >= BerrakBreakpoints.wide;

  void handleChooseCard(BuildContext modalContext) {
    Navigator.of(modalContext).pop();
    if (!context.mounted) return;
    showCardForm(context);
  }

  if (isWide) {
    return showGeneralDialog<void>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: true,
      barrierLabel: 'Kapat',
      barrierColor: Colors.black.withValues(alpha: 0.32),
      transitionDuration: Duration.zero,
      pageBuilder: (dialogContext, _, _) {
        return Dialog(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: SurfaceBox(
              padding: const EdgeInsets.all(24),
              child: SingleChildScrollView(
                child: AddDebtSheet(
                  isDialog: true,
                  onClose: () => Navigator.of(dialogContext).pop(),
                  onChooseCard: () => handleChooseCard(dialogContext),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  final tokens = context.berrak;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    useSafeArea: true,
    backgroundColor: tokens.surf,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(BerrakRadius.box),
      ),
    ),
    sheetAnimationStyle: AnimationStyle(
      duration: BerrakMotion.of(context, BerrakMotion.sheet),
      curve: BerrakMotion.drawer,
    ),
    builder: (sheetContext) {
      final sheetTokens = sheetContext.berrak;
      final viewInsetBottom = MediaQuery.viewInsetsOf(sheetContext).bottom;
      final safeBottom = MediaQuery.paddingOf(sheetContext).bottom;
      return ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.92,
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            viewInsetBottom + safeBottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: sheetTokens.line,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              AddDebtSheet(
                isDialog: false,
                onClose: () => Navigator.of(sheetContext).pop(),
                onChooseCard: () => handleChooseCard(sheetContext),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Önce borç türünü soran, ardından ilgili Berrak formunu gösteren içerik.
class AddDebtSheet extends StatefulWidget {
  const AddDebtSheet({
    super.key,
    required this.onClose,
    required this.onChooseCard,
    this.isDialog = false,
  });

  final VoidCallback onClose;
  final VoidCallback onChooseCard;
  final bool isDialog;

  @override
  State<AddDebtSheet> createState() => _AddDebtSheetState();
}

class _AddDebtSheetState extends State<AddDebtSheet> {
  DebtKind? _selectedKind;

  String get _title => switch (_selectedKind) {
    null => 'Borç ekle',
    DebtKind.card => 'Kart',
    DebtKind.loan => 'Kredi',
    DebtKind.kmh => 'KMH',
    DebtKind.personal => 'Kişisel borç',
  };

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (_selectedKind != null) ...[
              Pressable(
                semanticLabel: 'Geri',
                onTap: () => setState(() => _selectedKind = null),
                child: const Padding(
                  padding: EdgeInsets.only(right: 8, top: 2, bottom: 2),
                  child: PhIcon(Ph.caretLeft, size: 20),
                ),
              ),
            ],
            Expanded(
              child: Text(
                _title,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: tokens.text,
                ),
              ),
            ),
            if (widget.isDialog) ...[
              const SizedBox(width: 12),
              Pressable(
                onTap: widget.onClose,
                semanticLabel: 'Kapat',
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.raised,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: KeyLabel(
                    'esc',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: tokens.muted,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 16),
        if (_selectedKind == null)
          _DebtTypeStep(
            onSelect: (kind) {
              if (kind == DebtKind.card) {
                widget.onChooseCard();
              } else {
                setState(() => _selectedKind = kind);
              }
            },
          )
        else if (_selectedKind == DebtKind.loan)
          _LoanDebtForm(onSaved: widget.onClose)
        else if (_selectedKind == DebtKind.kmh)
          _KmhDebtForm(onSaved: widget.onClose)
        else
          _PersonalDebtForm(onSaved: widget.onClose),
      ],
    );
  }
}

class _DebtTypeStep extends StatelessWidget {
  const _DebtTypeStep({required this.onSelect});

  final ValueChanged<DebtKind> onSelect;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    final items = <(DebtKind, String, IconData)>[
      (DebtKind.card, 'Kart', Ph.creditCard),
      (DebtKind.loan, 'Kredi', Ph.receipt),
      (DebtKind.kmh, 'KMH', Ph.wallet),
      (DebtKind.personal, 'Kişisel borç', Ph.userCircle),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < items.length; i++)
          RowTile(
            leading: Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: tokens.raised,
                shape: BoxShape.circle,
              ),
              child: PhIcon(items[i].$3, size: 18, color: tokens.text),
            ),
            title: items[i].$2,
            trailing: PhIcon(Ph.caretRight, size: 16, color: tokens.muted),
            divider: i < items.length - 1,
            onTap: () => onSelect(items[i].$1),
          ),
      ],
    );
  }
}

class _LoanDebtForm extends ConsumerStatefulWidget {
  const _LoanDebtForm({required this.onSaved});

  final VoidCallback onSaved;

  @override
  ConsumerState<_LoanDebtForm> createState() => _LoanDebtFormState();
}

class _LoanDebtFormState extends ConsumerState<_LoanDebtForm> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _bankController = TextEditingController();
  final TextEditingController _principalController = TextEditingController();
  final TextEditingController _rateController = TextEditingController(
    text: '3,99',
  );
  final TextEditingController _termController = TextEditingController(
    text: '12',
  );

  LoanType _selectedType = LoanType.consumer;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    for (final ctrl in [
      _nameController,
      _bankController,
      _principalController,
      _rateController,
      _termController,
    ]) {
      ctrl.addListener(_rebuild);
    }
  }

  @override
  void dispose() {
    for (final ctrl in [
      _nameController,
      _bankController,
      _principalController,
      _rateController,
      _termController,
    ]) {
      ctrl
        ..removeListener(_rebuild)
        ..dispose();
    }
    super.dispose();
  }

  void _rebuild() => setState(() {});

  int? get _principalKurus => MoneyUtils.parseToKurus(_principalController.text);

  double? get _rate {
    final parsed = double.tryParse(
      _rateController.text.trim().replaceAll(',', '.'),
    );
    if (parsed == null || parsed < 0) return null;
    return parsed / 100.0;
  }

  int? get _termMonths {
    final parsed = int.tryParse(_termController.text.trim());
    if (parsed == null || parsed < 1 || parsed > 360) return null;
    return parsed;
  }

  bool get _canSave {
    if (_saving) return false;
    final principal = _principalKurus;
    return _nameController.text.trim().isNotEmpty &&
        principal != null &&
        principal > 0 &&
        _rate != null &&
        _termMonths != null;
  }

  Future<void> _submit() async {
    if (!_canSave) return;
    final name = _nameController.text.trim();
    final bank = _bankController.text.trim();
    final principal = _principalKurus!;
    final rate = _rate!;
    final term = _termMonths!;
    final firstDue = ref.read(todayProvider).add(const Duration(days: 30));

    setState(() => _saving = true);
    try {
      final schedule = LoanEngine.generateSchedule(
        principalKurus: principal,
        monthlyInterestRate: rate,
        termMonths: term,
        firstDueDate: firstDue,
        kkdfRate: _selectedType.defaultKkdfRate,
        bsmvRate: _selectedType.defaultBsmvRate,
      );
      await ref.read(databaseProvider).createLoan(
            name: name,
            bankName: bank.isEmpty ? null : bank,
            loanType: _selectedType.name,
            principalKurus: principal,
            monthlyInterestRate: rate,
            kkdfRate: _selectedType.defaultKkdfRate,
            bsmvRate: _selectedType.defaultBsmvRate,
            termMonths: term,
            monthlyInstallmentKurus: schedule.monthlyInstallmentKurus,
            firstDueDate: firstDue,
          );
      widget.onSaved();
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SheetLabel('Kredi türü'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final lt in LoanType.values)
              _ChoicePill(
                label: lt.label,
                selected: _selectedType == lt,
                onTap: () => setState(() => _selectedType = lt),
              ),
          ],
        ),
        const SizedBox(height: 14),
        const _SheetLabel('Kredi adı'),
        const SizedBox(height: 6),
        TextField(
          key: const Key('loanNameField'),
          controller: _nameController,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(hintText: 'Kredi adı'),
        ),
        const SizedBox(height: 14),
        const _SheetLabel('Banka'),
        const SizedBox(height: 6),
        TextField(
          key: const Key('loanBankField'),
          controller: _bankController,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(hintText: 'Banka'),
        ),
        const SizedBox(height: 14),
        const _SheetLabel('Anapara'),
        const SizedBox(height: 6),
        TextField(
          key: const Key('loanPrincipalField'),
          controller: _principalController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            prefixText: '₺ ',
            prefixStyle: TextStyle(color: tokens.muted, fontSize: 16),
            hintText: '0,00',
          ),
          style: const TextStyle(
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _SheetLabel('Aylık faiz (%)'),
                  const SizedBox(height: 6),
                  TextField(
                    key: const Key('loanRateField'),
                    controller: _rateController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(hintText: '3,99'),
                    style: const TextStyle(
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _SheetLabel('Vade (ay)'),
                  const SizedBox(height: 6),
                  TextField(
                    key: const Key('loanTermField'),
                    controller: _termController,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.done,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(3),
                    ],
                    decoration: const InputDecoration(hintText: '12'),
                    style: const TextStyle(
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        _SaveButton(
          key: const Key('saveLoanButton'),
          enabled: _canSave,
          onPressed: _submit,
        ),
      ],
    );
  }
}

class _KmhDebtForm extends ConsumerStatefulWidget {
  const _KmhDebtForm({required this.onSaved});

  final VoidCallback onSaved;

  @override
  ConsumerState<_KmhDebtForm> createState() => _KmhDebtFormState();
}

class _KmhDebtFormState extends ConsumerState<_KmhDebtForm> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _bankController = TextEditingController();
  final TextEditingController _limitController = TextEditingController();
  final TextEditingController _usedController = TextEditingController(
    text: '0',
  );
  final TextEditingController _rateController = TextEditingController(
    text: '5,00',
  );
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    for (final ctrl in [
      _nameController,
      _bankController,
      _limitController,
      _usedController,
      _rateController,
    ]) {
      ctrl.addListener(_rebuild);
    }
  }

  @override
  void dispose() {
    for (final ctrl in [
      _nameController,
      _bankController,
      _limitController,
      _usedController,
      _rateController,
    ]) {
      ctrl
        ..removeListener(_rebuild)
        ..dispose();
    }
    super.dispose();
  }

  void _rebuild() => setState(() {});

  int? get _limitKurus => MoneyUtils.parseToKurus(_limitController.text);

  int? get _usedKurus {
    final raw = _usedController.text.trim();
    if (raw.isEmpty) return 0;
    return MoneyUtils.parseToKurus(raw)?.abs();
  }

  double? get _rate {
    final parsed = double.tryParse(
      _rateController.text.trim().replaceAll(',', '.'),
    );
    if (parsed == null || parsed < 0) return null;
    return parsed / 100.0;
  }

  bool get _canSave {
    if (_saving) return false;
    final limit = _limitKurus;
    return _nameController.text.trim().isNotEmpty &&
        limit != null &&
        limit > 0 &&
        _usedKurus != null &&
        _rate != null;
  }

  Future<void> _submit() async {
    if (!_canSave) return;
    final name = _nameController.text.trim();
    final bankRaw = _bankController.text.trim();
    final bank = bankRaw.isEmpty ? name : bankRaw;
    final limit = _limitKurus!;
    final used = _usedKurus ?? 0;
    final rate = _rate!;

    setState(() => _saving = true);
    try {
      await ref.read(databaseProvider).createKmhAccount(
            name: name,
            bankName: bank,
            limitKurus: limit,
            initialBalanceKurus: -used,
            monthlyInterestRate: rate,
          );
      widget.onSaved();
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SheetLabel('Hesap adı'),
        const SizedBox(height: 6),
        TextField(
          key: const Key('kmhNameField'),
          controller: _nameController,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(hintText: 'Ek hesap'),
        ),
        const SizedBox(height: 14),
        const _SheetLabel('Banka'),
        const SizedBox(height: 6),
        TextField(
          key: const Key('kmhBankField'),
          controller: _bankController,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(hintText: 'Banka'),
        ),
        const SizedBox(height: 14),
        const _SheetLabel('Limit'),
        const SizedBox(height: 6),
        TextField(
          key: const Key('kmhLimitField'),
          controller: _limitController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            prefixText: '₺ ',
            prefixStyle: TextStyle(color: tokens.muted, fontSize: 16),
            hintText: '0,00',
          ),
          style: const TextStyle(
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 14),
        const _SheetLabel('Kullanılan'),
        const SizedBox(height: 6),
        TextField(
          key: const Key('kmhUsedField'),
          controller: _usedController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            prefixText: '₺ ',
            prefixStyle: TextStyle(color: tokens.muted, fontSize: 16),
            hintText: '0,00',
          ),
          style: const TextStyle(
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 14),
        const _SheetLabel('Aylık faiz (%)'),
        const SizedBox(height: 6),
        TextField(
          key: const Key('kmhRateField'),
          controller: _rateController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(hintText: '5,00'),
          style: const TextStyle(
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 24),
        _SaveButton(
          key: const Key('saveKmhButton'),
          enabled: _canSave,
          onPressed: _submit,
        ),
      ],
    );
  }
}

class _PersonalDebtForm extends ConsumerStatefulWidget {
  const _PersonalDebtForm({required this.onSaved});

  final VoidCallback onSaved;

  @override
  ConsumerState<_PersonalDebtForm> createState() => _PersonalDebtFormState();
}

class _PersonalDebtFormState extends ConsumerState<_PersonalDebtForm> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();
  String _direction = 'i_owe';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameController.addListener(_rebuild);
    _amountController.addListener(_rebuild);
  }

  @override
  void dispose() {
    _nameController
      ..removeListener(_rebuild)
      ..dispose();
    _amountController
      ..removeListener(_rebuild)
      ..dispose();
    super.dispose();
  }

  void _rebuild() => setState(() {});

  int? get _amountKurus => MoneyUtils.parseToKurus(_amountController.text);

  bool get _canSave {
    if (_saving) return false;
    final amount = _amountKurus;
    return _nameController.text.trim().isNotEmpty &&
        amount != null &&
        amount > 0;
  }

  Future<void> _submit() async {
    if (!_canSave) return;
    final name = _nameController.text.trim();
    final amount = _amountKurus!;

    setState(() => _saving = true);
    try {
      await ref.read(databaseProvider).createPersonalDebt(
            personName: name,
            direction: _direction,
            totalAmountKurus: amount,
          );
      widget.onSaved();
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: _ChoicePill(
                label: 'Borcum',
                selected: _direction == 'i_owe',
                onTap: () => setState(() => _direction = 'i_owe'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ChoicePill(
                label: 'Alacağım',
                selected: _direction == 'owed_to_me',
                onTap: () => setState(() => _direction = 'owed_to_me'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        const _SheetLabel('Kişi adı'),
        const SizedBox(height: 6),
        TextField(
          key: const Key('personalNameField'),
          controller: _nameController,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(hintText: 'Kişi adı'),
        ),
        const SizedBox(height: 14),
        const _SheetLabel('Tutar'),
        const SizedBox(height: 6),
        TextField(
          key: const Key('personalAmountField'),
          controller: _amountController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            prefixText: '₺ ',
            prefixStyle: TextStyle(color: tokens.muted, fontSize: 16),
            hintText: '0,00',
          ),
          style: const TextStyle(
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 24),
        _SaveButton(
          key: const Key('savePersonalDebtButton'),
          enabled: _canSave,
          onPressed: _submit,
        ),
      ],
    );
  }
}

class _SheetLabel extends StatelessWidget {
  const _SheetLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: context.berrak.muted,
      ),
    );
  }
}

class _ChoicePill extends StatelessWidget {
  const _ChoicePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? tokens.accentSoft : tokens.raised,
          borderRadius: BorderRadius.circular(BerrakRadius.chip),
          border: Border.all(
            color: selected ? tokens.accent : tokens.line,
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? tokens.accent : tokens.text,
          ),
        ),
      ),
    );
  }
}

class _SaveButton extends StatelessWidget {
  const _SaveButton({
    super.key,
    required this.enabled,
    required this.onPressed,
  });

  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    return SizedBox(
      height: 52,
      width: double.infinity,
      child: FilledButton(
        onPressed: enabled ? onPressed : null,
        style: FilledButton.styleFrom(
          backgroundColor: tokens.accent,
          foregroundColor: tokens.onAccent,
          disabledBackgroundColor: tokens.raised,
          disabledForegroundColor: tokens.muted,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(BerrakRadius.button),
          ),
          textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
        child: const Text('Kaydet'),
      ),
    );
  }
}
