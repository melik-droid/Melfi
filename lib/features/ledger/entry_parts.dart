import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../data/db/database.dart';
import '../../data/repos/wallet_settings.dart';
import '../../design/design.dart';
import '../categories/category_style.dart';
import '../wallet/card_face.dart';
import '../wallet/wallet_model.dart';
import '../wallet/wallet_ui.dart';
import '../../l10n/l10n.dart';

/// The large typed amount with a trailing accent caret; scales down to fit.
class AmountDisplay extends StatelessWidget {
  const AmountDisplay({
    super.key,
    required this.text,
    required this.empty,
    this.size = 50,
    this.height = 66,
  });

  final String text;
  final bool empty;
  final double size;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = Theme.of(context).textTheme.bodyMedium!.copyWith(
      fontSize: size,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.045 * size,
      height: 1.1,
      color: empty ? c.muted : c.text,
    );
    return SizedBox(
      height: height,
      width: double.infinity,
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(text, maxLines: 1, style: style),
              const SizedBox(width: 4),
              ExcludeSemantics(
                child: Container(
                  width: 2,
                  height: size * 0.8,
                  decoration: BoxDecoration(
                    color: c.accent,
                    borderRadius: BorderRadius.circular(1),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Three-column numeric keypad: `1–9`, `,`, `0` and backspace (`del`).
class Keypad extends StatelessWidget {
  const Keypad({super.key, required this.onKey, this.keyHeight = 44});

  final ValueChanged<String> onKey;
  final double keyHeight;

  static const _rows = [
    ['1', '2', '3'],
    ['4', '5', '6'],
    ['7', '8', '9'],
    [',', '0', 'del'],
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = Theme.of(context).textTheme.bodyMedium!
        .copyWith(fontSize: 23, fontWeight: FontWeight.w500, color: c.text);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final row in _rows)
            Row(
              children: [
                for (final k in row)
                  Expanded(
                    child: Pressable(
                      onTap: () => onKey(k),
                      haptic: Haptic.key,
                      semanticLabel: k == 'del'
                          ? context.l10n.keypadDelete
                          : null,
                      borderRadius: BorderRadius.circular(Radii.field),
                      child: SizedBox(
                        height: keyHeight,
                        child: Center(
                          child: k == 'del'
                              ? Icon(Lu.delete, size: 22, color: c.text)
                              : FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(k, style: style),
                                ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

final Map<LogicalKeyboardKey, String> _hardwareDigits = {
  LogicalKeyboardKey.digit0: '0',
  LogicalKeyboardKey.digit1: '1',
  LogicalKeyboardKey.digit2: '2',
  LogicalKeyboardKey.digit3: '3',
  LogicalKeyboardKey.digit4: '4',
  LogicalKeyboardKey.digit5: '5',
  LogicalKeyboardKey.digit6: '6',
  LogicalKeyboardKey.digit7: '7',
  LogicalKeyboardKey.digit8: '8',
  LogicalKeyboardKey.digit9: '9',
  LogicalKeyboardKey.numpad0: '0',
  LogicalKeyboardKey.numpad1: '1',
  LogicalKeyboardKey.numpad2: '2',
  LogicalKeyboardKey.numpad3: '3',
  LogicalKeyboardKey.numpad4: '4',
  LogicalKeyboardKey.numpad5: '5',
  LogicalKeyboardKey.numpad6: '6',
  LogicalKeyboardKey.numpad7: '7',
  LogicalKeyboardKey.numpad8: '8',
  LogicalKeyboardKey.numpad9: '9',
};

/// Maps a hardware key event to a [Keypad] token (`'0'`–`'9'`, `','`, `'del'`),
/// or `null` if it does not belong to the numeric keypad.
///
/// Checks [KeyEvent.character] first so shifted keys (such as Shift+4 → `$`)
/// do not type digits, falling back to [KeyEvent.logicalKey] only when
/// [KeyEvent.character] is `null`.
String? mapHardwareKeypadKey(KeyEvent event) {
  final k = event.logicalKey;
  if (k == LogicalKeyboardKey.backspace) return 'del';
  final ch = event.character;
  if (ch != null) {
    if (ch == ',' || ch == '.') return ',';
    if (ch.length == 1) {
      final code = ch.codeUnitAt(0);
      if (code >= 0x30 && code <= 0x39) return ch;
    }
    return null;
  }
  if (k == LogicalKeyboardKey.comma ||
      k == LogicalKeyboardKey.period ||
      k == LogicalKeyboardKey.numpadComma ||
      k == LogicalKeyboardKey.numpadDecimal) {
    return ',';
  }
  return _hardwareDigits[k];
}

/// Horizontal category selector with a trailing "Yeni" dashed square.
class CategoryStrip extends StatelessWidget {
  const CategoryStrip({
    super.key,
    required this.categories,
    required this.selectedId,
    required this.onSelect,
    required this.onNew,
  });

  final List<Category> categories;
  final String? selectedId;
  final ValueChanged<String> onSelect;
  final VoidCallback onNew;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return HStrip(
      gap: 4,
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
      children: [
        for (final cat in categories)
          _CategoryItem(
            category: cat,
            selected: cat.id == selectedId,
            onTap: () => onSelect(cat.id),
          ),
        Pressable(
          onTap: onNew,
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            width: 64,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ExcludeSemantics(
                  child: SizedBox.square(
                    dimension: 44,
                    child: CustomPaint(
                      painter: _DashedBoxPainter(
                        color: c.accent,
                        radius: 44 * 0.32,
                      ),
                      child: Center(
                        child: Icon(Lu.plus, size: 20, color: c.accent),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  context.l10n.keypadNew,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: walletText(
                    context,
                    11,
                    weight: FontWeight.w500,
                    color: c.accent,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CategoryItem extends StatelessWidget {
  const _CategoryItem({
    required this.category,
    required this.selected,
    required this.onTap,
  });

  final Category category;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return MergeSemantics(
      child: Semantics(
        selected: selected,
        child: Pressable(
          semanticLabel: category.name,
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          haptic: selected ? null : Haptic.select,
          child: SizedBox(
            width: 64,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CategoryIcon(
                  icon: category.icon,
                  color: category.color,
                  selected: selected,
                  size: 44,
                ),
                const SizedBox(height: 5),
                Text(
                  category.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: walletText(
                    context,
                    11,
                    weight: FontWeight.w500,
                    color: selected ? c.text : c.muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Horizontal payment selector: cards first (when passed), then accounts.
class PaymentStrip extends StatelessWidget {
  const PaymentStrip({
    super.key,
    required this.cards,
    required this.accounts,
    required this.selected,
    required this.prefs,
    required this.onSelect,
  });

  final List<CardView> cards;
  final List<AccountView> accounts;
  final PaymentRef? selected;
  final AppPrefs prefs;
  final ValueChanged<PaymentRef> onSelect;

  @override
  Widget build(BuildContext context) {
    // Each tile carries 4 px of outer ring space (2 px bg gap + 2 px ring),
    // so gap 4 + 4 + 4 = 12 px between tiles and 16 + 4 = 20 px side inset.
    return HStrip(
      gap: 4,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 2),
      children: [
        for (final card in cards)
          _CardTile(
            card: card,
            selected: selected == PaymentRef(PaymentKind.card, card.card.id),
            onTap: () => onSelect(PaymentRef(PaymentKind.card, card.card.id)),
          ),
        for (final account in accounts)
          _AccountTile(
            account: account,
            balanceText: prefs.money(account.balanceKurus),
            selected:
                selected == PaymentRef(PaymentKind.account, account.account.id),
            onTap: () =>
                onSelect(PaymentRef(PaymentKind.account, account.account.id)),
          ),
      ],
    );
  }
}

class _CardTile extends StatelessWidget {
  const _CardTile({
    required this.card,
    required this.selected,
    required this.onTap,
  });

  final CardView card;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final skin = skinOf(card.card.theme);
    final last4 = card.card.last4;
    return _PaymentTileFrame(
      name: card.card.name,
      selected: selected,
      onTap: onTap,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: skin.edge),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: skin.stops,
          stops: skin.positions,
        ),
      ),
      titleColor: skin.fg,
      sub: last4 != null && last4.isNotEmpty ? '••$last4' : null,
      subStyle: Theme.of(context).textTheme.bodyMedium!.copyWith(
        fontFamily: 'GeistMono',
        fontSize: 10,
        height: 1.2,
        color: skin.fg.withValues(alpha: 0.75),
      ),
    );
  }
}

class _AccountTile extends StatelessWidget {
  const _AccountTile({
    required this.account,
    required this.balanceText,
    required this.selected,
    required this.onTap,
  });

  final AccountView account;
  final String balanceText;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return _PaymentTileFrame(
      name: account.account.name,
      selected: selected,
      onTap: onTap,
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: c.line),
      ),
      titleColor: c.text,
      sub: balanceText,
      subStyle: Theme.of(context).textTheme.bodyMedium!.copyWith(
        fontSize: 10,
        height: 1.2,
        color: c.text.withValues(alpha: 0.75),
      ),
    );
  }
}

class _PaymentTileFrame extends StatelessWidget {
  const _PaymentTileFrame({
    required this.name,
    required this.selected,
    required this.onTap,
    required this.decoration,
    required this.titleColor,
    required this.sub,
    required this.subStyle,
  });

  final String name;
  final bool selected;
  final VoidCallback onTap;
  final BoxDecoration decoration;
  final Color titleColor;
  final String? sub;
  final TextStyle subStyle;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final duration = context.reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 160);
    final titleStyle = walletText(
      context,
      12,
      weight: FontWeight.w600,
      color: titleColor,
    ).copyWith(height: 1.2);

    return MergeSemantics(
      child: Semantics(
        selected: selected,
        child: Pressable(
          semanticLabel: name,
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          haptic: selected ? null : Haptic.select,
          child: AnimatedContainer(
            duration: duration,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: selected ? c.bg : null,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? c.accent : Colors.transparent,
                width: 2,
              ),
            ),
            child: Container(
              width: 98,
              height: 62,
              decoration: decoration,
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.3,
                child: Stack(
                  children: [
                    Positioned(
                      left: 9,
                      right: 9,
                      top: 8,
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: titleStyle,
                      ),
                    ),
                    if (sub != null)
                      Positioned(
                        left: 9,
                        right: 9,
                        bottom: 7,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(sub!, maxLines: 1, style: subStyle),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedBoxPainter extends CustomPainter {
  const _DashedBoxPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(0.75),
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    const dash = 5.0;
    const gap = 3.5;
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        final end = math.min(d + dash, metric.length);
        canvas.drawPath(metric.extractPath(d, end), paint);
        d += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBoxPainter old) =>
      old.color != color || old.radius != radius;
}

/// Compact date trigger next to the note field; toggles the calendar.
class DateButton extends StatelessWidget {
  const DateButton({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    const radius = BorderRadius.all(Radius.circular(Radii.field));
    return MergeSemantics(
      child: Semantics(
        value: label,
        child: Pressable(
          semanticLabel: context.l10n.pickDate,
          borderRadius: radius,
          onTap: onTap,
          child: Container(
            height: 44,
            constraints: const BoxConstraints(minWidth: 44),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: radius,
              border: Border.all(color: c.line),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Lu.calendar, size: 16, color: c.muted),
                const SizedBox(width: 6),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: walletText(context, 14, color: c.text),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Installment count selector for card expenses
/// (`Tek · 2 · 3 · 6 · 9 · 12 · Diğer`), with a 2–36 stepper under `Diğer`.
class InstallmentPicker extends StatelessWidget {
  const InstallmentPicker({
    super.key,
    required this.count,
    required this.custom,
    required this.note,
    required this.onSegmentChanged,
    required this.onCustomChanged,
  });

  static const presets = [1, 2, 3, 6, 9, 12];
  static const minCustom = 2;
  static const maxCustom = 36;

  final int count;
  final bool custom;
  final String note;
  final ValueChanged<int> onSegmentChanged;
  final ValueChanged<int> onCustomChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final labelStyle = walletText(context, 12, color: c.muted);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, box) => Row(
              children: [
                Expanded(
                  child: Text(
                    context.l10n.installmentLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: labelStyle,
                  ),
                ),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: box.maxWidth * 0.78),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerEnd,
                    child: Text(note, maxLines: 1, style: labelStyle),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          MSegmented<int>(
            semanticLabel: context.l10n.installmentCountLabel,
            segments: [
              MSegment(1, context.l10n.installmentOne),
              const MSegment(2, '2'),
              const MSegment(3, '3'),
              const MSegment(6, '6'),
              const MSegment(9, '9'),
              const MSegment(12, '12'),
              MSegment(0, context.l10n.installmentOther),
            ],
            value: custom ? 0 : count,
            onChanged: onSegmentChanged,
          ),
          if (custom) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                MIconButton(
                  icon: Lu.minus,
                  label: context.l10n.installmentFewer,
                  haptic: Haptic.select,
                  onPressed: count > minCustom
                      ? () => onCustomChanged(count - 1)
                      : null,
                ),
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          context.l10n.installmentCount(count),
                          maxLines: 1,
                          style: walletText(
                            context,
                            15,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                MIconButton(
                  icon: Lu.plus,
                  label: context.l10n.installmentMore,
                  haptic: Haptic.select,
                  onPressed: count < maxCustom
                      ? () => onCustomChanged(count + 1)
                      : null,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
