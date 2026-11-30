import 'package:material_ui/material_ui.dart';

import '../../design/design.dart';

/// A row of a settings card that leads somewhere.
class SettingRow extends StatelessWidget {
  const SettingRow({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    return Pressable(
      onTap: onTap,
      insetRing: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: text.bodyLarge!.copyWith(fontSize: 15),
                ),
              ),
              const SizedBox(width: 12),
              Icon(Lu.chevronRight, size: 18, color: c.muted),
            ],
          ),
        ),
      ),
    );
  }
}
