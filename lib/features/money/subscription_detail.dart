import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../design/design.dart';
import '../home/home_providers.dart';
import 'logic/subscription_cost.dart';

/// Opens subscription detail as a centred dialog with no animation on wide viewports.
Future<void> showSubscriptionDetailDialog(
  BuildContext context, {
  required String ruleId,
}) {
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
              child: SubscriptionDetailBody(
                ruleId: ruleId,
                onClose: () => Navigator.of(dialogContext).pop(),
                onCancelled: (onUndo) {
                  Navigator.of(dialogContext).pop();
                  if (!context.mounted) return;
                  showUndoToast(
                    context,
                    message: 'İptal edildi',
                    onUndo: onUndo,
                  );
                },
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// Full-page subscription detail route (`/money/sub/:id`) for narrow viewports.
class SubscriptionDetailScreen extends ConsumerWidget {
  const SubscriptionDetailScreen({super.key, required this.ruleId});

  final String ruleId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.berrak;
    final bottomPadding = MediaQuery.paddingOf(context).bottom + 96;

    return Scaffold(
      backgroundColor: tokens.bg,
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 12, 20, bottomPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Pressable(
                    semanticLabel: 'Geri',
                    onTap: () => context.pop(),
                    child: const Padding(
                      padding: EdgeInsets.all(4),
                      child: PhIcon(Ph.caretLeft, size: 22),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SubscriptionDetailBody(
                ruleId: ruleId,
                onCancelled: (onUndo) {
                  showUndoToast(
                    context,
                    message: 'İptal edildi',
                    onUndo: onUndo,
                  );
                  if (context.canPop()) {
                    context.pop();
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shared body for both the mobile subscription route and the wide centred dialog.
class SubscriptionDetailBody extends ConsumerWidget {
  const SubscriptionDetailBody({
    super.key,
    required this.ruleId,
    required this.onCancelled,
    this.onClose,
  });

  final String ruleId;
  final void Function(VoidCallback onUndo) onCancelled;
  final VoidCallback? onClose;

  String _monogramLetter(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return '?';
    return trimmed[0].toUpperCase();
  }

  String _resolveAccountName(
    String accountId,
    List<Account> accounts,
    List<(Account, CreditCardProfile)> cards,
    List<(Account, CreditCardProfile)> inputCards,
  ) {
    for (final a in accounts) {
      if (a.id == accountId) return a.name;
    }
    for (final (a, _) in cards) {
      if (a.id == accountId) return a.name;
    }
    for (final (a, _) in inputCards) {
      if (a.id == accountId) return a.name;
    }
    return '';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.berrak;
    final streamRules = ref.watch(recurringRulesStreamProvider).value;
    final inputRules = ref.watch(cashFlowInputsProvider).value?.rules;
    final rules = (streamRules != null && streamRules.isNotEmpty)
        ? streamRules
        : (inputRules ?? const <RecurringRule>[]);

    RecurringRule? rule;
    for (final r in rules) {
      if (r.id == ruleId) {
        rule = r;
        break;
      }
    }

    if (rule == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Text(
          'Abonelik bulunamadı.',
          style: TextStyle(fontSize: 15, color: tokens.muted),
        ),
      );
    }

    final currentRule = rule;
    final cost = subscriptionCost(currentRule, rules);
    final accounts =
        ref.watch(accountsStreamProvider).value ?? const <Account>[];
    final cards =
        ref.watch(creditCardsStreamProvider).value ??
        const <(Account, CreditCardProfile)>[];
    final inputCards =
        ref.watch(cashFlowInputsProvider).value?.cards ??
        const <(Account, CreditCardProfile)>[];
    final accountName = _resolveAccountName(
      currentRule.accountId,
      accounts,
      cards,
      inputCards,
    );

    final workHours = cost.workHours;
    // "Kart" only when it is charged to a credit card; otherwise "Hesap".
    final chargedToCard = [...cards, ...inputCards].any(
      (pair) => pair.$1.id == currentRule.accountId,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (onClose != null)
          Align(
            alignment: Alignment.centerRight,
            child: Pressable(
              onTap: onClose,
              semanticLabel: 'Kapat',
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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
          ),
        Center(
          child: Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: tokens.raised,
              shape: BoxShape.circle,
            ),
            child: Text(
              _monogramLetter(currentRule.title),
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w600,
                color: tokens.text,
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          currentRule.title,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w600,
            color: tokens.text,
          ),
        ),
        const SizedBox(height: 6),
        Center(
          child: MoneyText(
            currentRule.amountKurus,
            size: 28,
            weight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 24),
        SurfaceBox(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RowTile(
                title: 'Yıllık',
                amount: MoneyText(
                  cost.yearlyKurus,
                  size: 15,
                  weight: FontWeight.w600,
                ),
                divider: workHours != null || accountName.isNotEmpty,
              ),
              if (workHours != null)
                RowTile(
                  title: '≈ ${workHours.round()} saatlik çalışma',
                  divider: accountName.isNotEmpty,
                ),
              if (accountName.isNotEmpty)
                RowTile(
                  title: chargedToCard ? 'Kart' : 'Hesap',
                  amount: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 160),
                    child: Text(
                      accountName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: tokens.muted,
                      ),
                    ),
                  ),
                  divider: false,
                ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        SizedBox(
          height: 52,
          width: double.infinity,
          child: OutlinedButton(
            onPressed: () async {
              final db = ref.read(databaseProvider);
              await db.cancelRecurringRule(currentRule.id);
              onCancelled(
                () => unawaited(db.restoreRecurringRule(currentRule.id)),
              );
            },
            style: OutlinedButton.styleFrom(
              foregroundColor: tokens.debt,
              side: BorderSide(color: tokens.debt),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(BerrakRadius.button),
              ),
              textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            child: const Text('İptal ettim'),
          ),
        ),
      ],
    );
  }
}
