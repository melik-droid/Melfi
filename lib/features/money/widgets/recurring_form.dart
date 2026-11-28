import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/utils/money.dart';
import '../../../design/design.dart';
import '../../home/home_providers.dart';

const Set<String> _incomeAccountTypes = {'cash', 'checking', 'savings', 'kmh'};
const Set<String> _expenseAccountTypes = {
  'cash',
  'checking',
  'kmh',
  'credit_card',
};

/// Opens the recurring rule form (Gelir, Fatura, or Abonelik) as a bottom sheet
/// on narrow viewports (< 840 px) and as a centred dialog on wide viewports.
Future<void> showRecurringForm(
  BuildContext context, {
  required String kind,
  RecurringRule? edit,
}) {
  final isWide = MediaQuery.sizeOf(context).width >= BerrakBreakpoints.wide;
  final title = edit != null
      ? 'Düzenle'
      : switch (kind) {
          'income' => 'Gelir',
          'subscription' => 'Abonelik',
          _ => 'Fatura',
        };

  if (isWide) {
    return _showRecurringDialog(
      context,
      title: title,
      kind: kind,
      edit: edit,
    );
  }
  return _showRecurringSheet(
    context,
    title: title,
    kind: kind,
    edit: edit,
  );
}

Future<void> _showRecurringSheet(
  BuildContext context, {
  required String title,
  required String kind,
  required RecurringRule? edit,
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
      return SingleChildScrollView(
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
            _RecurringFormBody(
              kind: kind,
              edit: edit,
              onSaved: () => Navigator.of(sheetContext).pop(),
            ),
          ],
        ),
      );
    },
  );
}

Future<void> _showRecurringDialog(
  BuildContext context, {
  required String title,
  required String kind,
  required RecurringRule? edit,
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
                  _RecurringFormBody(
                    kind: kind,
                    edit: edit,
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

class _RecurringFormBody extends ConsumerStatefulWidget {
  const _RecurringFormBody({
    required this.kind,
    required this.edit,
    required this.onSaved,
  });

  final String kind;
  final RecurringRule? edit;
  final VoidCallback onSaved;

  @override
  ConsumerState<_RecurringFormBody> createState() => _RecurringFormBodyState();
}

class _RecurringFormBodyState extends ConsumerState<_RecurringFormBody> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _dayController = TextEditingController();

  bool _monthly = true;
  String? _selectedAccountId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final edit = widget.edit;
    if (edit != null) {
      _titleController.text = edit.title;
      _amountController.text = _formatInitialAmount(edit.amountKurus);
      _dayController.text = '${edit.dayOfMonth}';
      _selectedAccountId = edit.accountId;
      _monthly = true;
    } else {
      final today = ref.read(todayProvider);
      _dayController.text = '${today.day}';
    }
    _titleController.addListener(_rebuild);
    _amountController.addListener(_rebuild);
    _dayController.addListener(_rebuild);
  }

  @override
  void dispose() {
    _titleController
      ..removeListener(_rebuild)
      ..dispose();
    _amountController
      ..removeListener(_rebuild)
      ..dispose();
    _dayController
      ..removeListener(_rebuild)
      ..dispose();
    super.dispose();
  }

  void _rebuild() => setState(() {});

  String _formatInitialAmount(int kurus) {
    if (kurus <= 0) return '';
    final whole = kurus ~/ 100;
    final frac = kurus % 100;
    if (frac == 0) return '$whole';
    return '$whole,${frac.toString().padLeft(2, '0')}';
  }

  int? get _parsedAmountKurus =>
      MoneyUtils.parseToKurus(_amountController.text);

  int? get _parsedDay {
    final day = int.tryParse(_dayController.text.trim());
    if (day == null || day < 1 || day > 31) return null;
    return day;
  }

  bool get _needsDay => widget.edit != null || widget.kind != 'income' || _monthly;

  Account? _resolveAccount(List<Account> eligible) {
    if (eligible.isEmpty) return null;
    if (_selectedAccountId != null) {
      for (final acc in eligible) {
        if (acc.id == _selectedAccountId) return acc;
      }
    }
    if (widget.kind == 'subscription') {
      for (final acc in eligible) {
        if (acc.type == 'credit_card') return acc;
      }
    }
    for (final acc in eligible) {
      if (acc.type == 'checking') return acc;
    }
    return eligible.first;
  }

  Future<void> _submit(Account? activeAccount) async {
    if (_saving || activeAccount == null) return;
    final title = _titleController.text.trim();
    final amountKurus = _parsedAmountKurus;
    final day = _parsedDay;
    if (title.isEmpty || amountKurus == null || amountKurus <= 0) return;
    if (_needsDay && day == null) return;

    setState(() => _saving = true);
    try {
      final db = ref.read(databaseProvider);
      final edit = widget.edit;
      if (edit != null) {
        await db.updateRecurringRule(
          edit.id,
          title: title,
          amountKurus: amountKurus,
          dayOfMonth: day,
          accountId: activeAccount.id,
        );
      } else if (widget.kind == 'income' && !_monthly) {
        await db.recordTransaction(
          accountId: activeAccount.id,
          type: 'income',
          amountKurus: amountKurus,
          occurredAt: ref.read(todayProvider),
          description: title,
          isFixed: false,
        );
      } else {
        await db.createRecurringRule(
          title: title,
          accountId: activeAccount.id,
          amountKurus: amountKurus,
          dayOfMonth: day!,
          kind: widget.kind,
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
    final accounts =
        ref.watch(accountsStreamProvider).value ?? const <Account>[];
    final allowedTypes = widget.kind == 'income'
        ? _incomeAccountTypes
        : _expenseAccountTypes;
    final eligibleAccounts = accounts
        .where(
          (a) =>
              !a.isArchived &&
              a.deletedAt == null &&
              allowedTypes.contains(a.type),
        )
        .toList(growable: false);
    final activeAccount = _resolveAccount(eligibleAccounts);

    final amountKurus = _parsedAmountKurus;
    final canSave =
        !_saving &&
        _titleController.text.trim().isNotEmpty &&
        amountKurus != null &&
        amountKurus > 0 &&
        (!_needsDay || _parsedDay != null) &&
        activeAccount != null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _FormLabel('Başlık'),
        const SizedBox(height: 6),
        TextField(
          key: const Key('recurringTitleField'),
          controller: _titleController,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(hintText: 'Başlık'),
        ),
        const SizedBox(height: 14),
        _FormLabel('Tutar'),
        const SizedBox(height: 6),
        TextField(
          key: const Key('recurringAmountField'),
          controller: _amountController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: _needsDay
              ? TextInputAction.next
              : TextInputAction.done,
          decoration: InputDecoration(
            prefixText: '₺ ',
            prefixStyle: TextStyle(color: tokens.muted, fontSize: 16),
            hintText: '0,00',
          ),
          style: const TextStyle(
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        if (widget.kind == 'income' && widget.edit == null) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Her ay',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: tokens.text,
                  ),
                ),
              ),
              Switch(
                value: _monthly,
                onChanged: (value) => setState(() => _monthly = value),
              ),
            ],
          ),
        ],
        if (_needsDay) ...[
          const SizedBox(height: 14),
          _FormLabel('Gün'),
          const SizedBox(height: 6),
          TextField(
            key: const Key('recurringDayField'),
            controller: _dayController,
            keyboardType: TextInputType.number,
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
        const SizedBox(height: 16),
        _FormLabel('Hesap'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final acc in eligibleAccounts)
              _AccountChip(
                label: acc.name,
                isCard: acc.type == 'credit_card',
                selected: activeAccount?.id == acc.id,
                onTap: () => setState(() => _selectedAccountId = acc.id),
              ),
          ],
        ),
        const SizedBox(height: 24),
        SizedBox(
          height: 52,
          width: double.infinity,
          child: FilledButton(
            key: const Key('saveRecurring'),
            onPressed: canSave ? () => _submit(activeAccount) : null,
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

class _AccountChip extends StatelessWidget {
  const _AccountChip({
    required this.label,
    required this.isCard,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool isCard;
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
        decoration: BoxDecoration(
          color: selected ? tokens.accentSoft : tokens.raised,
          borderRadius: BorderRadius.circular(BerrakRadius.chip),
          border: Border.all(
            color: selected
                ? tokens.accent.withValues(alpha: 0.25)
                : Colors.transparent,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isCard) ...[
              PhIcon(
                Ph.creditCard,
                size: 15,
                color: selected ? tokens.accent : tokens.muted,
              ),
              const SizedBox(width: 6),
            ],
            Flexible(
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
          ],
        ),
      ),
    );
  }
}
