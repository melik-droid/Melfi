import 'package:material_ui/material_ui.dart';

import '../tokens.dart';
import 'button.dart';

/// One sentence, and at most one button.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium!
                .copyWith(color: context.colors.muted),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 14),
            MButton(
              label: actionLabel!,
              onPressed: onAction,
              kind: MButtonKind.outline,
              expand: false,
            ),
          ],
        ],
      ),
    );
  }
}
