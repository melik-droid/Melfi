import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/language.dart';
import '../../app/prefs.dart';
import '../../data/repos/savings_repo.dart';
import '../../data/repos/wallet_settings.dart';
import '../../data/sync/user_edits.dart';
import '../../design/design.dart';
import '../../domain/savings.dart';
import '../../l10n/l10n.dart';
import '../ledger/entry_sheet.dart';
import '../wallet/wallet_ui.dart';
import 'savings_model.dart';

/// Opens the expense sheet prefilled for buying the wish item [itemId]: its
/// name as the note, its price, the account holding most of its money; the
/// sheet guesses the category from the name, Diğer when nothing matches.
void openBuy(BuildContext context, String itemId) {
  final page = buyPage(context, itemId);
  if (page != null) showMelfiSheet<void>(context, page);
}

/// The prefilled expense page for buying [itemId]; null when it is gone.
SheetPage? buyPage(BuildContext context, String itemId) {
  final container = ProviderScope.containerOf(context, listen: false);
  final data = container.read(savingsProvider).value;
  final view = data?.items.where((i) => i.item.id == itemId).firstOrNull;
  if (view == null) return null;
  final item = view.item;
  final most = mostHeldAccount(ItemRef(itemId), data!.setAsides);
  final saved = view.savedKurus;

  return entryPage(
    prefill: EntryPrefill(
      amountKurus: item.priceKurus,
      note: item.name,
      payment: most == null ? null : PaymentRef(PaymentKind.account, most),
    ),
    banner: saved <= 0
        ? null
        : (payment) =>
              _Banner(saved: saved, byCard: payment?.kind == PaymentKind.card),
    onSave: (ref, draft) async {
      final repo = ref.read(savingsRepoProvider);
      final edits = ref.read(userEditsProvider);
      final toast = ref.read(toastProvider.notifier);
      final l10n = ref.read(l10nProvider);
      final added = await edits.over([item], () => repo.buy(itemId, draft));
      undoToast(
        toast,
        l10n.savingsBoughtToast(item.name),
        () => repo.undoBuy(itemId, added),
      );
    },
  );
}

/// What happens to the set-aside money with this payment.
class _Banner extends ConsumerWidget {
  const _Banner({required this.saved, required this.byCard});

  final int saved;
  final bool byCard;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final amount = ref.watch(prefsProvider).money(saved);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: c.accentSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        byCard
            ? context.l10n.savingsBuyByCard(amount)
            : context.l10n.savingsBuyFromAccount(amount),
        style: walletText(context, 13),
      ),
    );
  }
}
