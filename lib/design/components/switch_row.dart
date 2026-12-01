import 'package:material_ui/material_ui.dart';

import '../haptics.dart';
import '../tokens.dart';
import 'pressable.dart';

/// A setting with an on/off switch; the whole row toggles it.
class MSwitchRow extends StatelessWidget {
  const MSwitchRow({
    super.key,
    required this.label,
    this.sub,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String? sub;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;

    return MergeSemantics(
      child: Semantics(
        toggled: value,
        child: Pressable(
          onTap: () => onChanged(!value),
          haptic: Haptic.select,
          insetRing: true,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: text.bodyLarge!.copyWith(fontSize: 15),
                        ),
                        if (sub != null)
                          Text(
                            sub!,
                            style: text.bodySmall!.copyWith(color: c.muted),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  _Knob(value: value),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The switch on its own, for a table cell; [label] names it to screen readers.
class MSwitch extends StatelessWidget {
  const MSwitch({
    super.key,
    required this.value,
    required this.label,
    required this.onChanged,
  });

  final bool value;
  final String label;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      toggled: value,
      child: Pressable(
        semanticLabel: label,
        onTap: () => onChanged(!value),
        haptic: Haptic.select,
        borderRadius: BorderRadius.circular(13),
        child: SizedBox(
          width: 52,
          height: 44,
          child: Center(child: _Knob(value: value)),
        ),
      ),
    ),
  );
}

class _Knob extends StatelessWidget {
  const _Knob({required this.value});

  final bool value;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final duration = context.reduceMotion ? Duration.zero : Motion.segment;
    return AnimatedContainer(
      duration: duration,
      curve: Motion.curve,
      width: 44,
      height: 26,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: value ? c.accent : c.faint,
        borderRadius: BorderRadius.circular(13),
      ),
      child: AnimatedAlign(
        duration: duration,
        curve: Motion.curve,
        alignment: value ? Alignment.centerRight : Alignment.centerLeft,
        child: const DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Color(0x40000000),
                blurRadius: 3,
                offset: Offset(0, 1),
              ),
            ],
          ),
          child: SizedBox.square(dimension: 20),
        ),
      ),
    );
  }
}
