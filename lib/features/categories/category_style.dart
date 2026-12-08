import 'package:material_ui/material_ui.dart';

import '../../design/design.dart';

/// All 24 selectable category icons with their Turkish labels.
const List<(String name, String label)> categoryIcons = [
  ('shopping-cart', 'Market'),
  ('utensils', 'Yemek'),
  ('car', 'Ulaşım'),
  ('receipt', 'Fatura'),
  ('shirt', 'Giyim'),
  ('heart-pulse', 'Sağlık'),
  ('tv', 'Elektronik'),
  ('briefcase', 'Maaş'),
  ('laptop', 'Ek iş'),
  ('gift', 'Hediye'),
  ('ellipsis', 'Diğer'),
  ('house', 'Kira'),
  ('repeat', 'Abonelik'),
  ('ticket', 'Eğlence'),
  ('coffee', 'Kahve'),
  ('paw-print', 'Evcil'),
  ('dumbbell', 'Spor'),
  ('book-open', 'Kitap'),
  ('gamepad-2', 'Oyun'),
  ('trending-up', 'Yatırım'),
  ('percent', 'Faiz'),
  ('smartphone', 'Telefon'),
  ('graduation-cap', 'Eğitim'),
  ('plane', 'Seyahat'),
];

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

/// The eight category colours (ARGB ints, or `null` for neutral) with Turkish
/// labels.
const List<(int? color, String label)> categoryColors = [
  (null, 'Nötr'),
  (0xFF2D5BE3, 'Kobalt'),
  (0xFF12864F, 'Yeşil'),
  (0xFFB7791F, 'Hardal'),
  (0xFFD9480F, 'Turuncu'),
  (0xFFC2255C, 'Pembe'),
  (0xFF8B46D6, 'Mor'),
  (0xFF0C8599, 'Camgöbeği'),
];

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
