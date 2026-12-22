import 'package:material_ui/material_ui.dart';

import '../../design/design.dart';
import '../wallet/wallet_ui.dart';

/// A row of a settings card that leads somewhere.
class SettingRow extends StatelessWidget {
  const SettingRow({
    super.key,
    required this.label,
    this.value,
    required this.onTap,
  });

  final String label;

  /// What is chosen now, if the row says it.
  final String? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    return MergeSemantics(
      child: Pressable(
        onTap: onTap,
        insetRing: true,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: LayoutBuilder(
              builder: (context, box) => Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: text.bodyLarge!.copyWith(fontSize: 15),
                    ),
                  ),
                  if (value != null) ...[
                    const SizedBox(width: 12),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: box.maxWidth * 0.45,
                      ),
                      child: Text(
                        value!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodyMedium!.copyWith(color: c.muted),
                      ),
                    ),
                  ],
                  const SizedBox(width: 12),
                  Icon(Lu.chevronRight, size: 18, color: c.muted),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A row of a settings card that does something at once.
class SettingAction extends StatelessWidget {
  const SettingAction(
    this.label, {
    super.key,
    this.detail,
    required this.onTap,
    this.color,
  });

  final String label;

  /// A quieter line below.
  final String? detail;
  final VoidCallback? onTap;

  /// The accent unless given.
  final Color? color;

  @override
  Widget build(BuildContext context) => Pressable(
    insetRing: true,
    onTap: onTap,
    child: Container(
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      alignment: AlignmentDirectional.centerStart,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: walletText(
              context,
              15,
              color: color ?? context.colors.accent,
            ),
          ),
          if (detail case final detail?) ...[
            const SizedBox(height: 2),
            Text(
              detail,
              style: walletText(context, 13, color: context.colors.muted),
            ),
          ],
        ],
      ),
    ),
  );
}

/// Rows in one bordered card, divided.
class SettingCard extends StatelessWidget {
  const SettingCard(this.rows, {super.key});

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => MCard(
    padding: EdgeInsets.zero,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, row) in rows.indexed) ...[
          if (i > 0)
            Divider(height: 1, thickness: 1, color: context.colors.line),
          row,
        ],
      ],
    ),
  );
}

/// The heading over a group of rows.
class SettingTitle extends StatelessWidget {
  const SettingTitle(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 0, 2, 6),
    child: Semantics(
      header: true,
      child: Text(
        title,
        style: walletText(
          context,
          13,
          weight: FontWeight.w600,
          color: context.colors.muted,
        ),
      ),
    ),
  );
}
