import 'package:material_ui/material_ui.dart';

import '../../data/db/database.dart';
import '../categories/category_style.dart';

/// The tile in front of a movement: its category's icon, or for money that
/// only moves between two places, the icon of that kind of move.
class MoveMark extends StatelessWidget {
  const MoveMark({
    super.key,
    required this.category,
    required this.kind,
    this.size = 38,
  });

  final Category? category;

  /// The movement's kind, which names the icon when there is no category.
  final String kind;
  final double size;

  @override
  Widget build(BuildContext context) => CategoryIcon(
    icon:
        category?.icon ??
        switch (kind) {
          'transfer' => 'arrow-left-right',
          'card_payment' => 'credit-card',
          'debt_payment' => 'hand-coins',
          _ => 'ellipsis',
        },
    color: category?.color,
    size: size,
  );
}
