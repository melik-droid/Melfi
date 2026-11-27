import 'package:material_ui/material_ui.dart';

import '../tokens.dart';

void showUndoToast(
  BuildContext context, {
  required String message,
  required VoidCallback onUndo,
}) {
  final tokens = context.berrak;
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  // On wide screens a full-width bar would run under the sidebar; keep it
  // a compact pill instead.
  final isWide = MediaQuery.sizeOf(context).width >= BerrakBreakpoints.wide;
  messenger.showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      width: isWide ? 400 : null,
      duration: const Duration(seconds: 5),
      backgroundColor: tokens.text,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BerrakRadius.button),
      ),
      content: Text(message, style: TextStyle(color: tokens.bg)),
      action: SnackBarAction(
        label: 'Geri al',
        textColor: tokens.accentSoft,
        onPressed: onUndo,
      ),
    ),
  );
}
