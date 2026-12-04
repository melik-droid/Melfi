import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The parts of Cüzdan.
enum WalletPart { cards, accounts, debts }

/// What Cüzdan shows: a part, and the card opened in it, if any.
class WalletView {
  const WalletView({this.part = WalletPart.cards, this.selectedCardId});

  final WalletPart part;
  final String? selectedCardId;
}

/// Lets other screens (Özet) open Cüzdan on a part or a card.
class WalletViewNotifier extends Notifier<WalletView> {
  @override
  WalletView build() => const WalletView();

  /// Shows [part]; a card stays open only in the cards part.
  void showPart(WalletPart part) => state = WalletView(
    part: part,
    selectedCardId: part == WalletPart.cards ? state.selectedCardId : null,
  );

  /// Opens card [id], or goes back to all cards with `null`.
  void select(String? id) =>
      state = WalletView(part: state.part, selectedCardId: id);

  /// Back to all cards.
  void reset() => state = const WalletView();

  void showAccounts() => state = const WalletView(part: WalletPart.accounts);

  void showCard(String id) => state = WalletView(selectedCardId: id);
}

final walletViewProvider = NotifierProvider<WalletViewNotifier, WalletView>(
  WalletViewNotifier.new,
);
