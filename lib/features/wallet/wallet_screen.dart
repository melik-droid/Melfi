import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../design/design.dart';
import '../screen_frame.dart';
import 'accounts_section.dart';
import 'cards_section.dart';
import 'order_sheet.dart';
import 'wallet_model.dart';

enum _Part { cards, accounts }

/// Cüzdan: cards and accounts as they are now.
class WalletScreen extends ConsumerStatefulWidget {
  const WalletScreen({super.key});

  @override
  ConsumerState<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends ConsumerState<WalletScreen> {
  _Part _part = _Part.cards;
  String? _selected;

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(walletProvider);
    final wallet = value.value;
    // A card that was archived or deleted is no longer selected.
    final selected = wallet?.cards.any((c) => c.card.id == _selected) ?? false
        ? _selected
        : null;
    final showCards = _part == _Part.cards;

    final actions = <Widget>[
      if (selected != null)
        MButton(
          label: 'Tüm kartlar',
          kind: MButtonKind.outline,
          expand: false,
          onPressed: () => setState(() => _selected = null),
        )
      else if (showCards) ...[
        if (wallet?.cards.isNotEmpty ?? false)
          MButton(
            label: 'Sırala',
            icon: Lu.arrowUpDown,
            kind: MButtonKind.outline,
            expand: false,
            onPressed: () => showMelfiSheet<void>(context, orderPage()),
          ),
        MIconButton(
          icon: Lu.plus,
          label: 'Kart ekle',
          onPressed: () => openNewCard(context),
        ),
      ] else
        MIconButton(
          icon: Lu.plus,
          label: 'Hesap ekle',
          onPressed: () => openNewAccount(context),
        ),
    ];

    return ScreenFrame(
      children: [
        // Actions drop under the title when the screen is too narrow.
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: 8,
          children: [
            const ScreenTitle('Cüzdan'),
            Wrap(spacing: 6, runSpacing: 6, children: actions),
          ],
        ),
        const SizedBox(height: 12),
        if (selected == null) ...[
          MSegmented<_Part>(
            semanticLabel: 'Cüzdan bölümü',
            segments: const [
              MSegment(_Part.cards, 'Kartlar'),
              MSegment(_Part.accounts, 'Hesaplar'),
            ],
            value: _part,
            onChanged: (p) => setState(() => _part = p),
          ),
          const SizedBox(height: 16),
        ],
        if (value.hasError && wallet == null)
          const EmptyState(message: 'Cüzdan açılamadı.')
        else if (wallet != null)
          showCards
              ? CardsSection(
                  selectedId: selected,
                  onSelect: (id) => setState(() => _selected = id),
                )
              : const AccountsSection(),
      ],
    );
  }
}
