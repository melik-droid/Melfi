import 'package:material_ui/material_ui.dart';

import '../../design/design.dart';
import 'wallet_ui.dart';

/// The days 1–31 of a month to choose from.
class DayGrid extends StatelessWidget {
  const DayGrid({super.key, required this.selected, required this.onPick});

  final int? selected;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return LayoutBuilder(
      builder: (context, box) {
        final columns = (box.maxWidth / 44).floor().clamp(5, 7);
        final cell = box.maxWidth / columns;
        return Wrap(
          children: [
            for (var day = 1; day <= 31; day++)
              SizedBox(
                key: Key('day-$day'),
                width: cell,
                height: 44,
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: MergeSemantics(
                    child: Semantics(
                      selected: day == selected,
                      child: Pressable(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => onPick(day),
                        haptic: Haptic.select,
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: day == selected ? c.text : c.card,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: day == selected ? c.text : c.line,
                            ),
                          ),
                          child: Text(
                            '$day',
                            style: walletText(
                              context,
                              14,
                              weight: FontWeight.w500,
                              color: day == selected ? c.bg : c.text,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
