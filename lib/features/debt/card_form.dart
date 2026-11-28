import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/tr_finance_defaults.dart';
import '../../core/database/app_database.dart';
import '../../core/database/database_provider.dart';
import '../../core/financial_engine/credit_card_engine.dart';
import '../../core/utils/money.dart';
import '../../design/design.dart';
import '../home/home_providers.dart';

/// Kullanıcının kart yüzü için seçebileceği 8 renk.
const List<int> kCardColorChoices = [
  0xFF1E3A8A,
  0xFF0E0E12,
  0xFF4B3FF2,
  0xFFB4232B,
  0xFF0B6E4F,
  0xFFC9A227,
  0xFF6B7280,
  0xFFE5E7EB,
];

/// Kart ekleme (veya [editAccountId] verilmişse düzenleme) formunu dar
/// ekranlarda alt sayfa, geniş ekranlarda (>= 840 px) ortalanmış pencere
/// olarak kök gezgin üzerinde açar.
Future<void> showCardForm(BuildContext context, {String? editAccountId}) async {
  final isWide = MediaQuery.sizeOf(context).width >= BerrakBreakpoints.wide;
  final db = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(databaseProvider);

  (Account, CreditCardProfile)? editing;
  if (editAccountId != null) {
    final cards = await db.watchCreditCards().first;
    for (final pair in cards) {
      if (pair.$1.id == editAccountId) {
        editing = pair;
        break;
      }
    }
    if (!context.mounted) return;
  }

  final title = editing != null ? 'Düzenle' : 'Kart ekle';

  if (isWide) {
    return _showCardDialog(context, title: title, editing: editing);
  }
  return _showCardSheet(context, title: title, editing: editing);
}

Future<void> _showCardSheet(
  BuildContext context, {
  required String title,
  required (Account, CreditCardProfile)? editing,
}) {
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
              Text(
                title,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: sheetTokens.text,
                ),
              ),
              const SizedBox(height: 16),
              CardForm(
                initialCard: editing,
                onSaved: () => Navigator.of(sheetContext).pop(),
              ),
            ],
          ),
        ),
      );
    },
  );
}

Future<void> _showCardDialog(
  BuildContext context, {
  required String title,
  required (Account, CreditCardProfile)? editing,
}) {
  return showGeneralDialog<void>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: true,
    barrierLabel: 'Kapat',
    barrierColor: Colors.black.withValues(alpha: 0.32),
    transitionDuration: Duration.zero,
    pageBuilder: (dialogContext, _, _) {
      final tokens = dialogContext.berrak;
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
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: tokens.text,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Pressable(
                        onTap: () => Navigator.of(dialogContext).pop(),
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
                  ),
                  const SizedBox(height: 16),
                  CardForm(
                    initialCard: editing,
                    onSaved: () => Navigator.of(dialogContext).pop(),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// Canlı kart yüzü önizlemeli kart ekleme / düzenleme formu.
class CardForm extends ConsumerStatefulWidget {
  const CardForm({super.key, this.initialCard, required this.onSaved});

  final (Account, CreditCardProfile)? initialCard;
  final VoidCallback onSaved;

  @override
  ConsumerState<CardForm> createState() => _CardFormState();
}

class _CardFormState extends ConsumerState<CardForm> {
  final TextEditingController _bankController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _last4Controller = TextEditingController();
  final TextEditingController _limitController = TextEditingController();
  final TextEditingController _debtController = TextEditingController();
  final TextEditingController _closingDayController = TextEditingController();
  final TextEditingController _dueDayController = TextEditingController();

  int _selectedColorHex = kCardColorChoices.first;
  bool _saving = false;

  bool get _isEditing => widget.initialCard != null;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialCard;
    if (initial != null) {
      final (account, profile) = initial;
      _bankController.text = account.bankName ?? '';
      _nameController.text = account.name;
      _last4Controller.text = profile.last4 ?? '';
      _limitController.text = _formatInputAmount(profile.creditLimitKurus);
      final currentDebt = account.balanceKurus < 0 ? -account.balanceKurus : 0;
      _debtController.text = _formatInputAmount(currentDebt);
      _closingDayController.text = '${profile.closingDay}';
      _dueDayController.text = '${profile.dueDay}';
      _selectedColorHex = account.colorHex;
    } else {
      _debtController.text = '0';
      _closingDayController.text = '10';
      _dueDayController.text = '20';
    }

    for (final ctrl in [
      _bankController,
      _nameController,
      _last4Controller,
      _limitController,
      _debtController,
      _closingDayController,
      _dueDayController,
    ]) {
      ctrl.addListener(_rebuild);
    }
  }

  @override
  void dispose() {
    for (final ctrl in [
      _bankController,
      _nameController,
      _last4Controller,
      _limitController,
      _debtController,
      _closingDayController,
      _dueDayController,
    ]) {
      ctrl
        ..removeListener(_rebuild)
        ..dispose();
    }
    super.dispose();
  }

  void _rebuild() => setState(() {});

  String _formatInputAmount(int kurus) {
    if (kurus <= 0) return '0';
    final whole = kurus ~/ 100;
    final frac = kurus % 100;
    if (frac == 0) return '$whole';
    return '$whole,${frac.toString().padLeft(2, '0')}';
  }

  int? get _parsedLimitKurus => MoneyUtils.parseToKurus(_limitController.text);

  int? get _parsedDebtKurus {
    final raw = _debtController.text.trim();
    if (raw.isEmpty) return 0;
    return MoneyUtils.parseToKurus(raw);
  }

  int? _parseDay(String raw) {
    final day = int.tryParse(raw.trim());
    if (day == null || day < 1 || day > 31) return null;
    return day;
  }

  int? get _parsedClosingDay => _parseDay(_closingDayController.text);
  int? get _parsedDueDay => _parseDay(_dueDayController.text);

  bool get _isLast4Valid {
    final raw = _last4Controller.text.trim();
    return raw.isEmpty || (raw.length == 4 && RegExp(r'^\d{4}$').hasMatch(raw));
  }

  bool get _canSave {
    if (_saving) return false;
    final name = _nameController.text.trim();
    final limit = _parsedLimitKurus;
    final debt = _parsedDebtKurus;
    return name.isNotEmpty &&
        limit != null &&
        limit > 0 &&
        (_isEditing || (debt != null && debt >= 0)) &&
        _parsedClosingDay != null &&
        _parsedDueDay != null &&
        _isLast4Valid;
  }

  Future<void> _submit() async {
    if (!_canSave) return;
    final name = _nameController.text.trim();
    final bankRaw = _bankController.text.trim();
    final bankName = bankRaw.isEmpty ? name : bankRaw;
    final last4Raw = _last4Controller.text.trim();
    final last4 = last4Raw.isEmpty ? null : last4Raw;
    final limitKurus = _parsedLimitKurus!;
    final debtKurus = _parsedDebtKurus ?? 0;
    final closingDay = _parsedClosingDay!;
    final dueDay = _parsedDueDay!;

    setState(() => _saving = true);
    try {
      final db = ref.read(databaseProvider);
      final initial = widget.initialCard;
      if (initial != null) {
        await db.updateCreditCard(
          initial.$1.id,
          name: name,
          bankName: bankName,
          colorHex: _selectedColorHex,
          last4: last4,
          creditLimitKurus: limitKurus,
          closingDay: closingDay,
          dueDay: dueDay,
        );
      } else {
        final minRate = CreditCardEngine.defaultMinPaymentRateForLimit(
          limitKurus,
        );
        await db.createCreditCard(
          name: name,
          bankName: bankName,
          creditLimitKurus: limitKurus,
          currentDebtKurus: debtKurus,
          closingDay: closingDay,
          dueDay: dueDay,
          minPaymentRate: minRate,
          contractualMonthlyRate:
              TrFinanceDefaults.creditCardContractualMonthlyRate,
          overdueMonthlyRate: TrFinanceDefaults.creditCardOverdueMonthlyRate,
          kkdfRate: TrFinanceDefaults.kkdfRate,
          bsmvRate: TrFinanceDefaults.bsmvRate,
          colorHex: _selectedColorHex,
          last4: last4,
        );
      }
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
    final today = ref.watch(todayProvider);

    final previewBank = _bankController.text.trim().isEmpty
        ? 'Banka'
        : _bankController.text.trim();
    final previewName = _nameController.text.trim().isEmpty
        ? 'Kart adı'
        : _nameController.text.trim();
    final previewLast4 = _last4Controller.text.trim().isEmpty
        ? '••••'
        : _last4Controller.text.trim();
    final previewDebt = _isEditing
        ? (widget.initialCard!.$1.balanceKurus < 0
              ? -widget.initialCard!.$1.balanceKurus
              : 0)
        : ((_parsedDebtKurus ?? 0) < 0 ? 0 : (_parsedDebtKurus ?? 0));
    final previewPeriod = CreditCardEngine.statementPeriodForDate(
      referenceDate: today,
      closingDay: _parsedClosingDay ?? 10,
      dueDay: _parsedDueDay ?? 20,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final width = math.min(constraints.maxWidth, 340.0);
            return Center(
              child: CardFace(
                width: width,
                color: Color(_selectedColorHex),
                bank: previewBank,
                name: previewName,
                last4: previewLast4,
                debtKurus: previewDebt,
                dueDate: previewPeriod.dueDate,
              ),
            );
          },
        ),
        const SizedBox(height: 20),
        const _FormLabel('Banka'),
        const SizedBox(height: 6),
        TextField(
          key: const Key('cardBankField'),
          controller: _bankController,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(hintText: 'Banka'),
        ),
        const SizedBox(height: 14),
        const _FormLabel('Kart adı'),
        const SizedBox(height: 6),
        TextField(
          key: const Key('cardNameField'),
          controller: _nameController,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(hintText: 'Kart adı'),
        ),
        const SizedBox(height: 14),
        const _FormLabel('Son 4 hane'),
        const SizedBox(height: 6),
        TextField(
          key: const Key('cardLast4Field'),
          controller: _last4Controller,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.next,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(4),
          ],
          decoration: const InputDecoration(hintText: '0000'),
          style: const TextStyle(
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 16),
        const _FormLabel('Renk'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final hex in kCardColorChoices)
              _ColorSwatch(
                hex: hex,
                selected: _selectedColorHex == hex,
                onTap: () => setState(() => _selectedColorHex = hex),
              ),
          ],
        ),
        const SizedBox(height: 16),
        const _FormLabel('Limit'),
        const SizedBox(height: 6),
        TextField(
          key: const Key('cardLimitField'),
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
        if (!_isEditing) ...[
          const SizedBox(height: 14),
          const _FormLabel('Borç'),
          const SizedBox(height: 6),
          TextField(
            key: const Key('cardDebtField'),
            controller: _debtController,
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
        ],
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _FormLabel('Kesim'),
                  const SizedBox(height: 6),
                  TextField(
                    key: const Key('cardClosingDayField'),
                    controller: _closingDayController,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(2),
                    ],
                    decoration: const InputDecoration(hintText: '1–31'),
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
                  const _FormLabel('Son ödeme'),
                  const SizedBox(height: 6),
                  TextField(
                    key: const Key('cardDueDayField'),
                    controller: _dueDayController,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.done,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(2),
                    ],
                    decoration: const InputDecoration(hintText: '1–31'),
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
        SizedBox(
          height: 52,
          width: double.infinity,
          child: FilledButton(
            key: const Key('saveCard'),
            onPressed: _canSave ? _submit : null,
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
        ),
      ],
    );
  }
}

class _FormLabel extends StatelessWidget {
  const _FormLabel(this.text);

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

class _ColorSwatch extends StatelessWidget {
  const _ColorSwatch({
    required this.hex,
    required this.selected,
    required this.onTap,
  });

  final int hex;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    final color = Color(hex);
    final checkColor = color.computeLuminance() > 0.5
        ? const Color(0xFF0E0E12)
        : Colors.white;
    final keyHex = '0x${hex.toRadixString(16).toUpperCase().padLeft(8, '0')}';

    return Pressable(
      key: Key('cardColor_$keyHex'),
      semanticLabel: 'Renk $keyHex',
      onTap: onTap,
      child: Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? tokens.accent : tokens.line,
            width: selected ? 2.5 : 1,
          ),
        ),
        child: selected ? PhIcon(PhBold.check, size: 16, color: checkColor) : null,
      ),
    );
  }
}
