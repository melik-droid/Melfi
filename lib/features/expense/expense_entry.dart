import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/database/database_provider.dart';
import '../../design/design.dart';
import 'expense_actions.dart';
import 'expense_form.dart';

/// Opens "Harcama gir" as a bottom sheet on narrow viewports (< 840 px) and
/// as a centred dialog on wide viewports (>= 840 px).
Future<void> showExpenseEntry(BuildContext context) {
  final isWide = MediaQuery.sizeOf(context).width >= BerrakBreakpoints.wide;
  final db = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(databaseProvider);

  void handleSaved(BuildContext modalContext, SavedExpense saved) {
    Navigator.of(modalContext).pop();
    if (!context.mounted) return;
    showUndoToast(
      context,
      message: 'Kaydedildi',
      onUndo: () {
        unawaited(undoExpense(db, saved));
      },
    );
  }

  if (isWide) {
    return _showExpenseDialog(context, handleSaved);
  }
  return _showExpenseSheet(context, handleSaved);
}

Future<void> _showExpenseSheet(
  BuildContext context,
  void Function(BuildContext modalContext, SavedExpense saved) onSaved,
) {
  final tokens = context.berrak;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    // The shell's branch navigator sits under the tab bar; the root one
    // puts the sheet above it.
    useRootNavigator: true,
    useSafeArea: true,
    backgroundColor: tokens.surf,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(BerrakRadius.box),
      ),
    ),
    sheetAnimationStyle: AnimationStyle(
      duration: BerrakMotion.of(context, BerrakMotion.sheet),
      curve: BerrakMotion.drawer,
    ),
    builder: (sheetContext) {
      final sheetTokens = sheetContext.berrak;
      final viewInsetBottom = MediaQuery.viewInsetsOf(sheetContext).bottom;
      final safeBottom = MediaQuery.paddingOf(sheetContext).bottom;
      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          viewInsetBottom + safeBottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: sheetTokens.line,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Harcama gir',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: sheetTokens.text,
              ),
            ),
            const SizedBox(height: 16),
            ExpenseForm(onSaved: (saved) => onSaved(sheetContext, saved)),
          ],
        ),
      );
    },
  );
}

Future<void> _showExpenseDialog(
  BuildContext context,
  void Function(BuildContext modalContext, SavedExpense saved) onSaved,
) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Kapat',
    barrierColor: Colors.black.withValues(alpha: 0.32),
    transitionDuration: Duration.zero,
    pageBuilder: (dialogContext, _, _) {
      final tokens = dialogContext.berrak;
      return Dialog(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: SurfaceBox(
            padding: const EdgeInsets.all(24),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Harcama gir',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: tokens.text,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Pressable(
                        onTap: () => Navigator.of(dialogContext).pop(),
                        semanticLabel: 'Kapat',
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: tokens.raised,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: KeyLabel(
                            'esc',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: tokens.muted,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ExpenseForm(
                    keyboardMode: true,
                    onSaved: (saved) => onSaved(dialogContext, saved),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}
