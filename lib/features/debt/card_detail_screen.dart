import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/database/app_database.dart';
import '../../core/database/database_provider.dart';
import '../../core/financial_engine/credit_card_engine.dart';
import '../../core/financial_engine/debt_plan.dart';
import '../../core/utils/money.dart';
import '../../design/design.dart';
import '../expense/expense_entry.dart';
import '../home/home_providers.dart';
import '../home/widgets/free_amount.dart';
import '../money/moves_screen.dart';
import 'card_form.dart';
import 'debt_actions.dart';

/// Kredi kartı detay ekranı (`/debt/card/:id`).
class CardDetailScreen extends ConsumerWidget {
  const CardDetailScreen({super.key, required this.accountId});

  final String accountId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.berrak;
    final cards =
        ref.watch(creditCardsStreamProvider).value ??
        const <(Account, CreditCardProfile)>[];
    (Account, CreditCardProfile)? card;
    for (final pair in cards) {
      if (pair.$1.id == accountId) {
        card = pair;
        break;
      }
    }

    final router = GoRouter.maybeOf(context);
    final canPop = router?.canPop() ?? Navigator.of(context).canPop();
    final bottomPadding = MediaQuery.paddingOf(context).bottom + 96;

    return Scaffold(
      backgroundColor: tokens.bg,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: canPop
            ? Pressable(
                semanticLabel: 'Geri',
                onTap: () {
                  if (router != null && router.canPop()) {
                    router.pop();
                  } else if (Navigator.of(context).canPop()) {
                    Navigator.of(context).pop();
                  } else {
                    router?.go('/debt');
                  }
                },
                child: const Center(child: PhIcon(Ph.caretLeft, size: 22)),
              )
            : null,
        title: card != null
            ? Text(
                card.$1.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: tokens.text,
                ),
              )
            : null,
        actions: [
          if (card != null)
            TextButton(
              onPressed: () => showCardForm(context, editAccountId: accountId),
              child: Text(
                'Düzenle',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: tokens.accent,
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 8, 20, bottomPadding),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: CardDetailBody(accountId: accountId),
            ),
          ),
        ),
      ),
    );
  }
}

/// Kart detay içeriği; hem tam ekran [CardDetailScreen] hem geniş ekrandaki
/// sağ panel tarafından kullanılır.
class CardDetailBody extends ConsumerWidget {
  const CardDetailBody({
    super.key,
    required this.accountId,
    this.showEditAction = false,
  });

  final String accountId;
  final bool showEditAction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.berrak;
    final today = ref.watch(todayProvider);
    final cardsAsync = ref.watch(creditCardsStreamProvider);
    final cards = cardsAsync.value ?? const <(Account, CreditCardProfile)>[];

    (Account, CreditCardProfile)? pair;
    for (final item in cards) {
      if (item.$1.id == accountId) {
        pair = item;
        break;
      }
    }

    if (cardsAsync.isLoading && pair == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (pair == null) {
      return SurfaceBox(
        padding: const EdgeInsets.all(20),
        child: Text(
          'Kart bulunamadı.',
          style: TextStyle(fontSize: 14, color: tokens.muted),
        ),
      );
    }

    final (account, profile) = pair;
    final debtKurus = account.balanceKurus < 0 ? -account.balanceKurus : 0;
    final limitKurus = profile.creditLimitKurus;
    final minPaymentKurus = cardMinimumKurus(account, profile);
    final bestDay = bestPurchaseDay(profile, today);
    final period = CreditCardEngine.statementPeriodForDate(
      referenceDate: today,
      closingDay: profile.closingDay,
      dueDay: profile.dueDay,
    );
    final trap = minimumTrap(
      balanceKurus: debtKurus,
      effectiveRate: cardEffectiveRate(profile),
      minPaymentRate: profile.minPaymentRate,
    );

    final startMonth = DateTime(period.startDate.year, period.startDate.month);
    final closingMonth = DateTime(
      period.closingDate.year,
      period.closingDate.month,
    );
    final startTxs =
        ref.watch(monthTransactionsProvider(startMonth)).value ??
        const <Transaction>[];
    final closingTxs = closingMonth == startMonth
        ? const <Transaction>[]
        : (ref.watch(monthTransactionsProvider(closingMonth)).value ??
              const <Transaction>[]);

    final allPeriodCandidates = <Transaction>[];
    final seenIds = <String>{};
    for (final tx in [...closingTxs, ...startTxs]) {
      if (seenIds.add(tx.id)) {
        allPeriodCandidates.add(tx);
      }
    }

    final periodTxs = <Transaction>[
      for (final tx in allPeriodCandidates)
        if (tx.deletedAt == null &&
            tx.accountId == account.id &&
            tx.type == 'expense' &&
            !_dateOnly(tx.occurredAt).isBefore(period.startDate) &&
            !_dateOnly(tx.occurredAt).isAfter(period.closingDate))
          tx,
    ]..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));

    final periodTotalKurus = periodSpendingKurus(
      card: account,
      profile: profile,
      txs: allPeriodCandidates,
      today: today,
    );

    final dateFmt = DateFormat('d MMMM', 'tr_TR');
    final shortDateFmt = DateFormat('d MMM', 'tr_TR');
    final closingLabel = dateFmt.format(period.closingDate);
    final dueLabel = dateFmt.format(period.dueDate);

    final usageRatio = limitKurus > 0
        ? (debtKurus / limitKurus).clamp(0.0, 1.0)
        : 0.0;
    final usageColor = usageRatio >= 0.8 ? tokens.debt : tokens.accent;
    final barParts = <(double, Color)>[
      if (usageRatio > 0) (usageRatio, usageColor),
      if (usageRatio < 1.0) (1.0 - usageRatio, tokens.line),
    ];

    final bankLabel = (account.bankName != null && account.bankName!.isNotEmpty)
        ? account.bankName!
        : account.name;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showEditAction) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  account.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: tokens.text,
                  ),
                ),
              ),
              TextButton(
                onPressed: () =>
                    showCardForm(context, editAccountId: account.id),
                child: Text(
                  'Düzenle',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: tokens.accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        LayoutBuilder(
          builder: (context, constraints) {
            final width = math.min(constraints.maxWidth, 380.0);
            return Center(
              child: CardFace(
                width: width,
                color: Color(account.colorHex),
                bank: bankLabel,
                name: account.name,
                last4: profile.last4 ?? '••••',
                debtKurus: debtKurus,
                dueDate: period.dueDate,
              ),
            );
          },
        ),
        const SizedBox(height: 20),
        SurfaceBox(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              RowTile(
                title: 'Kesim',
                amount: Text(
                  closingLabel,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: tokens.text,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              RowTile(
                title: 'Son ödeme',
                amount: Text(
                  dueLabel,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: tokens.text,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 13),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Limit',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: tokens.text,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Text(
                              'Kullanılan ${MoneyUtils.formatKurus(debtKurus, compactDecimalsIfZero: true)} / ${MoneyUtils.formatKurus(limitKurus, compactDecimalsIfZero: true)}',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: tokens.muted,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    BerrakBar(barParts, height: 6),
                  ],
                ),
              ),
              Divider(height: 1, thickness: 1, color: tokens.line),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 13),
                child: Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'Asgari ödeme',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                              color: tokens.text,
                            ),
                          ),
                          const EstimateChip(),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 140),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: MoneyText(
                          minPaymentKurus,
                          size: 15,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, thickness: 1, color: tokens.line),
              RowTile(
                title: 'En iyi alım günü',
                amount: Text(
                  '$bestDay',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: tokens.text,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                divider: false,
              ),
            ],
          ),
        ),
        if (debtKurus > 0) ...[
          const SizedBox(height: 16),
          SurfaceBox(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Asgari ödeme tuzağı',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: tokens.text,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Sadece asgari öderseniz ${trap.months} ay, toplam faiz ${MoneyUtils.formatKurus(trap.totalInterestKurus)}',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: tokens.debt,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 24),
        SectionHeader(
          'Bu dönemin harcamaları',
          trailing: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 132),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: MoneyText(
                periodTotalKurus,
                size: 15,
                weight: FontWeight.w600,
                color: tokens.muted,
              ),
            ),
          ),
        ),
        if (periodTxs.isEmpty)
          SurfaceBox(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            child: Text(
              'Bu dönem harcama yok.',
              style: TextStyle(fontSize: 14, color: tokens.muted),
            ),
          )
        else
          SurfaceBox(
            padding: EdgeInsets.zero,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < periodTxs.length; i++)
                  MoveRow(
                    tx: periodTxs[i],
                    accountName: shortDateFmt.format(periodTxs[i].occurredAt),
                    divider: i < periodTxs.length - 1,
                    onTap: () => showExpenseEntry(context, edit: periodTxs[i]),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 24),
        SizedBox(
          height: 52,
          width: double.infinity,
          child: FilledButton(
            key: const Key('payCardButton'),
            onPressed: () => _showCardPaymentModal(
              context,
              cardAccountId: account.id,
              debtKurus: debtKurus,
              minPaymentKurus: minPaymentKurus,
            ),
            style: FilledButton.styleFrom(
              backgroundColor: tokens.accent,
              foregroundColor: tokens.onAccent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(BerrakRadius.button),
              ),
              textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            child: const Text('Ödeme yaptım'),
          ),
        ),
      ],
    );
  }
}

DateTime _dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

Future<void> _showCardPaymentModal(
  BuildContext context, {
  required String cardAccountId,
  required int debtKurus,
  required int minPaymentKurus,
}) {
  final isWide = MediaQuery.sizeOf(context).width >= BerrakBreakpoints.wide;
  final db = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(databaseProvider);

  void handlePaid(BuildContext modalContext, String txId) {
    Navigator.of(modalContext).pop();
    if (!context.mounted) return;
    showUndoToast(
      context,
      message: 'Ödeme kaydedildi',
      onUndo: () => unawaited(undoCardPayment(db, txId)),
    );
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
                            'Ödeme yaptım',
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
                    _CardPaymentForm(
                      cardAccountId: cardAccountId,
                      debtKurus: debtKurus,
                      minPaymentKurus: minPaymentKurus,
                      onSaved: (txId) => handlePaid(dialogContext, txId),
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
              'Ödeme yaptım',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: sheetTokens.text,
              ),
            ),
            const SizedBox(height: 16),
            _CardPaymentForm(
              cardAccountId: cardAccountId,
              debtKurus: debtKurus,
              minPaymentKurus: minPaymentKurus,
              onSaved: (txId) => handlePaid(sheetContext, txId),
            ),
          ],
        ),
      );
    },
  );
}

class _CardPaymentForm extends ConsumerStatefulWidget {
  const _CardPaymentForm({
    required this.cardAccountId,
    required this.debtKurus,
    required this.minPaymentKurus,
    required this.onSaved,
  });

  final String cardAccountId;
  final int debtKurus;
  final int minPaymentKurus;
  final ValueChanged<String> onSaved;

  @override
  ConsumerState<_CardPaymentForm> createState() => _CardPaymentFormState();
}

class _CardPaymentFormState extends ConsumerState<_CardPaymentForm> {
  final TextEditingController _amountController = TextEditingController();
  String? _selectedSourceId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _amountController.text = _formatInputAmount(widget.minPaymentKurus);
    _amountController.addListener(_rebuild);
  }

  @override
  void dispose() {
    _amountController
      ..removeListener(_rebuild)
      ..dispose();
    super.dispose();
  }

  void _rebuild() => setState(() {});

  String _formatInputAmount(int kurus) {
    if (kurus <= 0) return '';
    final whole = kurus ~/ 100;
    final frac = kurus % 100;
    if (frac == 0) return '$whole';
    return '$whole,${frac.toString().padLeft(2, '0')}';
  }

  int? get _parsedAmountKurus =>
      MoneyUtils.parseToKurus(_amountController.text);

  Account? _resolveSource(List<Account> sources) {
    if (sources.isEmpty) return null;
    if (_selectedSourceId != null) {
      for (final acc in sources) {
        if (acc.id == _selectedSourceId) return acc;
      }
    }
    for (final acc in sources) {
      if (acc.type == 'checking') return acc;
    }
    return sources.first;
  }

  Future<void> _submit(Account? source) async {
    if (_saving || source == null) return;
    final amountKurus = _parsedAmountKurus;
    if (amountKurus == null || amountKurus <= 0) return;

    setState(() => _saving = true);
    try {
      final db = ref.read(databaseProvider);
      final txId = await payCard(
        db,
        fromAccountId: source.id,
        cardAccountId: widget.cardAccountId,
        amountKurus: amountKurus,
        at: ref.read(todayProvider),
      );
      widget.onSaved(txId);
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
    final sourceAccounts = accounts
        .where(
          (a) =>
              !a.isArchived &&
              a.deletedAt == null &&
              (a.type == 'cash' || a.type == 'checking'),
        )
        .toList(growable: false);
    final activeSource = _resolveSource(sourceAccounts);
    final amountKurus = _parsedAmountKurus;
    final canSave =
        !_saving &&
        amountKurus != null &&
        amountKurus > 0 &&
        activeSource != null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Tutar',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: tokens.muted,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          key: const Key('payAmountField'),
          controller: _amountController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            prefixText: '₺ ',
            prefixStyle: TextStyle(color: tokens.muted, fontSize: 16),
            hintText: '0,00',
          ),
          style: const TextStyle(
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _PayChip(
              label: 'Asgari',
              selected:
                  widget.minPaymentKurus > 0 &&
                  amountKurus == widget.minPaymentKurus,
              onTap: () => _amountController.text = _formatInputAmount(
                widget.minPaymentKurus,
              ),
            ),
            _PayChip(
              label: 'Tamamı',
              selected: widget.debtKurus > 0 && amountKurus == widget.debtKurus,
              onTap: () => _amountController.text = _formatInputAmount(
                widget.debtKurus,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          'Hesap',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: tokens.muted,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final acc in sourceAccounts)
              _PayChip(
                label: acc.name,
                selected: activeSource?.id == acc.id,
                onTap: () => setState(() => _selectedSourceId = acc.id),
              ),
          ],
        ),
        const SizedBox(height: 24),
        SizedBox(
          height: 52,
          width: double.infinity,
          child: FilledButton(
            key: const Key('saveCardPayment'),
            onPressed: canSave ? () => _submit(activeSource) : null,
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

class _PayChip extends StatelessWidget {
  const _PayChip({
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
        decoration: BoxDecoration(
          color: selected ? tokens.accentSoft : tokens.raised,
          borderRadius: BorderRadius.circular(BerrakRadius.chip),
          border: Border.all(
            color: selected
                ? tokens.accent.withValues(alpha: 0.25)
                : Colors.transparent,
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
