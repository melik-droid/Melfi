import 'package:material_ui/material_ui.dart';

import '../../design/design.dart';
import '../../l10n/l10n.dart';

/// The 24 selectable category icons, in the order the form shows them. Their
/// names for screen readers come from [categoryIconLabel].
const List<String> categoryIconNames = [
  'shopping-cart',
  'utensils',
  'car',
  'receipt',
  'shirt',
  'heart-pulse',
  'tv',
  'briefcase',
  'laptop',
  'gift',
  'ellipsis',
  'house',
  'repeat',
  'ticket',
  'coffee',
  'paw-print',
  'dumbbell',
  'book-open',
  'gamepad-2',
  'trending-up',
  'percent',
  'smartphone',
  'graduation-cap',
  'plane',
];

/// The name of the icon [name], for screen readers.
String categoryIconLabel(AppLocalizations l10n, String name) =>
    l10n.categoryIconName('${categoryIconNames.indexOf(name)}');

const Map<String, IconData> _iconMap = {
  'shopping-cart': Lu.shoppingCart,
  'utensils': Lu.utensils,
  'car': Lu.car,
  'receipt': Lu.receipt,
  'shirt': Lu.shirt,
  'heart-pulse': Lu.heartPulse,
  'tv': Lu.tv,
  'briefcase': Lu.briefcase,
  'laptop': Lu.laptop,
  'gift': Lu.gift,
  'ellipsis': Lu.ellipsis,
  'house': Lu.house,
  'repeat': Lu.repeat,
  'ticket': Lu.ticket,
  'coffee': Lu.coffee,
  'paw-print': Lu.pawPrint,
  'dumbbell': Lu.dumbbell,
  'book-open': Lu.bookOpen,
  'gamepad-2': Lu.gamepad2,
  'trending-up': Lu.trendingUp,
  'percent': Lu.percent,
  'smartphone': Lu.smartphone,
  'graduation-cap': Lu.graduationCap,
  'plane': Lu.plane,
  // For movements without a category; not offered to categories.
  'arrow-left-right': Lu.arrowLeftRight,
  'credit-card': Lu.creditCard,
  'hand-coins': Lu.handCoins,
};

/// Resolves a stored Lucide icon [name] to its [IconData]; unknown names fall
/// back to [Lu.ellipsis].
IconData categoryIcon(String name) => _iconMap[name] ?? Lu.ellipsis;

/// The eight category colours (ARGB ints, or `null` for neutral). Their names
/// for screen readers come from [categoryColorLabel].
const List<int?> categoryColors = [
  null,
  0xFF2D5BE3,
  0xFF12864F,
  0xFFB7791F,
  0xFFD9480F,
  0xFFC2255C,
  0xFF8B46D6,
  0xFF0C8599,
];

/// The name of the colour at [index] in [categoryColors].
String categoryColorLabel(AppLocalizations l10n, int index) =>
    l10n.categoryColorName('$index');

/// Foreground tint for a category [color] in the current theme. In dark theme
/// colours are mixed 35 % toward white to keep at least 3:1 against `surface`.
Color categoryTint(int? color, BuildContext context) {
  if (color == null) return context.colors.ink2;
  final base = Color(color);
  return Theme.of(context).brightness == Brightness.dark
      ? Color.lerp(base, Colors.white, 0.35)!
      : base;
}

/// A rounded square tile showing a category's icon.
class CategoryIcon extends StatelessWidget {
  const CategoryIcon({
    super.key,
    required this.icon,
    this.color,
    this.selected = false,
    this.size = 44,
  });

  final String icon;
  final int? color;
  final bool selected;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final background = selected ? c.text : c.surface;
    final foreground = selected ? c.bg : categoryTint(color, context);

    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(size * 0.32),
        ),
        child: Icon(categoryIcon(icon), size: size * 0.46, color: foreground),
      ),
    );
  }
}
