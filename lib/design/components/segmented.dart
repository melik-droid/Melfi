import 'package:material_ui/material_ui.dart';

import '../haptics.dart';
import '../tokens.dart';
import 'pressable.dart';

class MSegment<T> {
  const MSegment(this.value, this.label);

  final T value;
  final String label;
}

/// A row of options with a thumb that slides to the selected one.
class MSegmented<T> extends StatelessWidget {
  const MSegmented({
    super.key,
    required this.segments,
    required this.value,
    required this.onChanged,
    this.semanticLabel,
  });

  static const double _height = 44;
  static const double _inset = 3;

  final List<MSegment<T>> segments;
  final T value;
  final ValueChanged<T> onChanged;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final duration = context.reduceMotion ? Duration.zero : Motion.segment;
    final selected = segments.indexWhere((s) => s.value == value);

    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: semanticLabel,
      child: Container(
        height: _height,
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(Radii.segment),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = (constraints.maxWidth - 2 * _inset) / segments.length;
            return Stack(
              children: [
                if (selected >= 0)
                  AnimatedPositionedDirectional(
                    duration: duration,
                    curve: Motion.curve,
                    start: _inset + selected * width,
                    top: _inset,
                    bottom: _inset,
                    width: width,
                    child: DecoratedBox(
                      key: const Key('segmentedThumb'),
                      decoration: BoxDecoration(
                        color: c.segmentThumb,
                        borderRadius: BorderRadius.circular(Radii.segmentThumb),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x24000000),
                            blurRadius: 3,
                            offset: Offset(0, 1),
                          ),
                        ],
                      ),
                    ),
                  ),
                Positioned.fill(
                  left: _inset,
                  right: _inset,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (i, segment) in segments.indexed)
                        Expanded(
                          child: MergeSemantics(
                            child: Semantics(
                              selected: i == selected,
                              child: Pressable(
                                borderRadius: BorderRadius.circular(
                                  Radii.segmentThumb,
                                ),
                                onTap: () {
                                  if (i == selected) return;
                                  Haptics.play(Haptic.select);
                                  onChanged(segment.value);
                                },
                                child: Center(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: AnimatedDefaultTextStyle(
                                        duration: duration,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium!
                                            .copyWith(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w500,
                                              color: i == selected
                                                  ? c.text
                                                  : c.muted,
                                            ),
                                        child: Text(segment.label),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
