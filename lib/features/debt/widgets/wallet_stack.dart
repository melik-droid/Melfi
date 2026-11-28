import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/financial_engine/credit_card_engine.dart';
import '../../../design/design.dart';

/// Kredi kartlarını Wallet tarzı üst üste yığın olarak gösterir.
///
/// En yeni kart en arkada durur; arka kartlar 56 px görünür pay bırakır.
/// Arka karta dokunmak kartı öne taşır; öndeki karta dokunmak [onOpen]
/// geri çağrısını tetikler.
class WalletStack extends StatefulWidget {
  const WalletStack({
    super.key,
    required this.cards,
    required this.onOpen,
    this.onFrontChanged,
    this.today,
  });

  final List<(Account, CreditCardProfile)> cards;
  final ValueChanged<String> onOpen;
  final ValueChanged<String>? onFrontChanged;
  final DateTime? today;

  @override
  State<WalletStack> createState() => _WalletStackState();
}

class _WalletStackState extends State<WalletStack> {
  static const double _peek = 56.0;
  static const double _aspectRatio = 1.586;
  static const double _maxCardWidth = 380.0;

  /// Kart hesap kimlikleri arkadan öne (index 0 = en arka, last = en ön).
  late List<String> _order;

  @override
  void initState() {
    super.initState();
    _order = _initialOrder(widget.cards);
  }

  @override
  void didUpdateWidget(covariant WalletStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    final incomingIds = {for (final pair in widget.cards) pair.$1.id};
    final kept = [
      for (final id in _order)
        if (incomingIds.contains(id)) id,
    ];
    final keptSet = kept.toSet();
    final added = [
      for (final pair in widget.cards.reversed)
        if (!keptSet.contains(pair.$1.id)) pair.$1.id,
    ];
    // Yeni eklenen kartlar en arkaya yerleşir.
    _order = [...added, ...kept];
  }

  List<String> _initialOrder(List<(Account, CreditCardProfile)> cards) {
    return [for (final pair in cards.reversed) pair.$1.id];
  }

  void _handleTap(String accountId, {required bool isFront}) {
    if (isFront) {
      widget.onOpen(accountId);
      return;
    }
    setState(() {
      _order.remove(accountId);
      _order.add(accountId);
    });
    widget.onFrontChanged?.call(accountId);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.cards.isEmpty) {
      return const SizedBox.shrink();
    }

    final byId = {for (final pair in widget.cards) pair.$1.id: pair};
    final ordered = [
      for (final id in _order)
        if (byId[id] != null) byId[id]!,
    ];
    if (ordered.isEmpty) {
      return const SizedBox.shrink();
    }

    final refDate = widget.today ?? DateTime.now();
    final duration = BerrakMotion.of(context, BerrakMotion.sheet);
    final reducedMotion = duration == Duration.zero;

    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : _maxCardWidth;
        final cardWidth = math.min(availableWidth, _maxCardWidth);
        final cardHeight = cardWidth / _aspectRatio;
        final totalHeight = cardHeight + (ordered.length - 1) * _peek;

        return Center(
          child: SizedBox(
            width: cardWidth,
            height: totalHeight,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                for (var i = 0; i < ordered.length; i++)
                  _buildPositionedCard(
                    pair: ordered[i],
                    slotIndex: i,
                    isFront: i == ordered.length - 1,
                    cardWidth: cardWidth,
                    refDate: refDate,
                    duration: duration,
                    reducedMotion: reducedMotion,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPositionedCard({
    required (Account, CreditCardProfile) pair,
    required int slotIndex,
    required bool isFront,
    required double cardWidth,
    required DateTime refDate,
    required Duration duration,
    required bool reducedMotion,
  }) {
    final (account, profile) = pair;
    final debtKurus = account.balanceKurus < 0 ? -account.balanceKurus : 0;
    final bankLabel = (account.bankName != null && account.bankName!.isNotEmpty)
        ? account.bankName!
        : account.name;
    final period = CreditCardEngine.statementPeriodForDate(
      referenceDate: refDate,
      closingDay: profile.closingDay,
      dueDay: profile.dueDay,
    );

    final face = CardFace(
      width: cardWidth,
      color: Color(account.colorHex),
      bank: bankLabel,
      name: account.name,
      last4: profile.last4 ?? '••••',
      debtKurus: debtKurus,
      dueDate: period.dueDate,
    );

    final content = Pressable(
      semanticLabel: isFront ? '${account.name} detayı' : '${account.name} öne getir',
      onTap: () => _handleTap(account.id, isFront: isFront),
      child: isFront
          ? KeyedSubtree(key: const Key('walletFront'), child: face)
          : face,
    );

    final topOffset = slotIndex * _peek;
    final cardKey = ValueKey<String>('wallet_card_${account.id}');

    if (reducedMotion) {
      return Positioned(
        key: cardKey,
        left: 0,
        right: 0,
        top: topOffset,
        child: content,
      );
    }

    return AnimatedPositioned(
      key: cardKey,
      left: 0,
      right: 0,
      top: topOffset,
      duration: duration,
      curve: BerrakMotion.drawer,
      child: content,
    );
  }
}
