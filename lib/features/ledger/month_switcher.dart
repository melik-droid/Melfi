import 'package:material_ui/material_ui.dart';

import '../../design/design.dart';
import '../wallet/wallet_ui.dart';
import '../../l10n/l10n.dart';

/// The month between its two arrows; a missing callback dims that arrow. It
/// shrinks rather than overflow.
class MonthSwitcher extends StatelessWidget {
  const MonthSwitcher({
    super.key,
    required this.title,
    this.onPrev,
    this.onNext,
    required this.onPick,
  });

  final String title;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Each arrow draws at the outer side of its target, so the control
          // lines up with whatever sits at the same edge.
          _MonthArrow(
            icon: Lu.chevronLeft,
            label: context.l10n.previousMonth,
            onTap: onPrev,
            alignment: AlignmentDirectional.centerStart,
          ),
          _MonthButton(label: title, onTap: onPick),
          _MonthArrow(
            icon: Lu.chevronRight,
            label: context.l10n.nextMonth,
            onTap: onNext,
            alignment: AlignmentDirectional.centerEnd,
          ),
        ],
      ),
    ),
  );
}

class _MonthArrow extends StatelessWidget {
  const _MonthArrow({
    required this.icon,
    required this.label,
    required this.onTap,
    required this.alignment,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Opacity(
      opacity: onTap == null ? 0.35 : 1,
      child: Pressable(
        semanticLabel: label,
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        haptic: Haptic.select,
        child: SizedBox.square(
          dimension: 44,
          child: Align(
            alignment: alignment,
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: c.card,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: c.line),
              ),
              child: Center(child: Icon(icon, size: 16, color: c.text)),
            ),
          ),
        ),
      ),
    );
  }
}

class _MonthButton extends StatelessWidget {
  const _MonthButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Pressable(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
        child: Center(
          child: Container(
            constraints: const BoxConstraints(minHeight: 34),
            padding: const EdgeInsets.fromLTRB(12, 6, 10, 6),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: c.line),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  style: walletText(context, 14, weight: FontWeight.w500),
                ),
                const SizedBox(width: 6),
                ExcludeSemantics(
                  child: Icon(Lu.chevronDown, size: 14, color: c.muted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
