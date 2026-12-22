import 'package:material_ui/material_ui.dart';

import '../../design/design.dart';
import '../../l10n/l10n.dart';
import 'onboarding_step.dart';

/// How many steps there are and which one this is.
class StepDots extends StatelessWidget {
  const StepDots({super.key, required this.count, required this.index});

  static const double height = 6;
  static const double _current = 22;

  final int count;

  /// The step on screen, from 0.
  final int index;

  @override
  Widget build(BuildContext context) {
    final c = StepColors.of(context);
    return Semantics(
      label: context.l10n.welcomeStep(index + 1, count),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: height,
        children: [
          for (var i = 0; i < count; i++)
            AnimatedContainer(
              duration: context.reduceMotion ? Duration.zero : Motion.fold,
              curve: Motion.ui,
              width: i == index ? _current : height,
              height: height,
              decoration: ShapeDecoration(
                color: i == index ? c.button : c.dot,
                shape: const StadiumBorder(),
              ),
            ),
        ],
      ),
    );
  }
}
