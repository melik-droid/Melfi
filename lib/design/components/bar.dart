import 'package:material_ui/material_ui.dart';

class BerrakBar extends StatelessWidget {
  const BerrakBar(this.parts, {super.key, this.height = 6});

  final List<(double flex, Color color)> parts;
  final double height;

  @override
  Widget build(BuildContext context) {
    final active = [
      for (final part in parts)
        if (part.$1 > 0) part,
    ];
    if (active.isEmpty) {
      return SizedBox(height: height);
    }

    final total = active.fold<double>(0, (sum, part) => sum + part.$1);
    final radius = BorderRadius.circular(height / 2);

    return SizedBox(
      height: height,
      child: Row(
        children: [
          for (var i = 0; i < active.length; i++) ...[
            if (i > 0) const SizedBox(width: 3),
            Expanded(
              flex: ((active[i].$1 / total) * 1000).round().clamp(1, 1000000),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: active[i].$2,
                  borderRadius: radius,
                ),
                child: SizedBox(height: height),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
