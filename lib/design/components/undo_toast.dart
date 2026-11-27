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
  messenger.showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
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
