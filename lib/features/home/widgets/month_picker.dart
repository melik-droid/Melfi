import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design/design.dart';

/// Türkçe ay-yıl etiketini baş harfi büyük biçimde döndürür (örn. "Kasım 2026").
String formatMonthYearTr(DateTime month) {
  final raw = DateFormat('LLLL y', 'tr_TR').format(month);
  if (raw.isEmpty) return raw;
  return '${raw[0].toUpperCase()}${raw.substring(1)}';
}

/// Özet ekranının üst çubuğundaki ay seçici (`‹ Kasım 2026 ›`).
class MonthPicker extends StatelessWidget {
  const MonthPicker({
    super.key,
    required this.month,
    required this.onPrevious,
    required this.onNext,
  });

  final DateTime month;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Pressable(
          semanticLabel: 'Önceki ay',
          onTap: onPrevious,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: PhIcon(Ph.caretLeft, size: 18, color: tokens.muted),
          ),
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            formatMonthYearTr(month),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: tokens.text,
            ),
          ),
        ),
        const SizedBox(width: 4),
        Pressable(
          semanticLabel: 'Sonraki ay',
          onTap: onNext,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: PhIcon(Ph.caretRight, size: 18, color: tokens.muted),
          ),
        ),
      ],
    );
  }
}
