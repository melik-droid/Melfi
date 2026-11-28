import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../design/design.dart';

/// Displays one recurring category section (Gelir, Faturalar, or Abonelikler).
class RecurringSection extends StatelessWidget {
  const RecurringSection({
    super.key,
    required this.title,
    required this.kind,
    required this.rules,
    required this.emptyText,
    required this.onAdd,
    required this.onTapRule,
    this.emptyActionLabel,
  });

  final String title;
  final String kind;
  final List<RecurringRule> rules;
  final String emptyText;
  final String? emptyActionLabel;
  final VoidCallback onAdd;
  final ValueChanged<RecurringRule> onTapRule;

  String _monogramLetter(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return '?';
    return trimmed[0].toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    final isSubscription = kind == 'subscription';
    final isIncome = kind == 'income';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title,
          trailing: Pressable(
            onTap: onAdd,
            semanticLabel: '$title ekle',
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Text(
                'Ekle',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: tokens.accent,
                ),
              ),
            ),
          ),
        ),
        SurfaceBox(
          child: rules.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        emptyText,
                        style: TextStyle(fontSize: 14, color: tokens.muted),
                      ),
                      if (emptyActionLabel != null) ...[
                        const SizedBox(height: 12),
                        Pressable(
                          onTap: onAdd,
                          semanticLabel: emptyActionLabel,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              color: tokens.accentSoft,
                              borderRadius: BorderRadius.circular(
                                BerrakRadius.button,
                              ),
                            ),
                            child: Text(
                              emptyActionLabel!,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: tokens.accent,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < rules.length; i++)
                      RowTile(
                        leading: isSubscription
                            ? Monogram(_monogramLetter(rules[i].title))
                            : null,
                        title: rules[i].title,
                        subtitle: 'Her ay ${rules[i].dayOfMonth}',
                        amount: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 140),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: MoneyText(
                              rules[i].amountKurus,
                              size: 15,
                              weight: FontWeight.w600,
                              color: isIncome ? tokens.income : tokens.text,
                            ),
                          ),
                        ),
                        trailing: isSubscription
                            ? PhIcon(
                                Ph.caretRight,
                                size: 16,
                                color: tokens.muted,
                              )
                            : null,
                        divider: i < rules.length - 1,
                        onTap: () => onTapRule(rules[i]),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}
