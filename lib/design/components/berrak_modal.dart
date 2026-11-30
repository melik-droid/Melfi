import 'package:material_ui/material_ui.dart';

import '../tokens.dart';
import 'key_label.dart';
import 'list_parts.dart';
import 'pressable.dart';

/// Opens [builder]'s content as a bottom sheet below the wide breakpoint and
/// as a centred, non-animated dialog at or above it. Both open on the root
/// navigator so they sit above the tab bar.
///
/// [builder] gets a `close` callback that pops the modal.
Future<T?> showBerrakModal<T>(
  BuildContext context, {
  required String title,
  required Widget Function(BuildContext context, void Function([T? result]) close)
  builder,
}) {
  final isWide = MediaQuery.sizeOf(context).width >= BerrakBreakpoints.wide;

  if (isWide) {
    return showGeneralDialog<T>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: true,
      barrierLabel: 'Kapat',
      barrierColor: Colors.black.withValues(alpha: 0.32),
      transitionDuration: Duration.zero,
      pageBuilder: (dialogContext, _, _) {
        final tokens = dialogContext.berrak;
        void close([T? result]) => Navigator.of(dialogContext).pop(result);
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
                        Expanded(child: _ModalTitle(title)),
                        const SizedBox(width: 12),
                        Pressable(
                          onTap: close,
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
                    builder(dialogContext, close),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  final tokens = context.berrak;
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    useSafeArea: true,
    backgroundColor: tokens.surf,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(BerrakRadius.box)),
    ),
    sheetAnimationStyle: AnimationStyle(
      duration: BerrakMotion.of(context, BerrakMotion.sheet),
      curve: BerrakMotion.drawer,
    ),
    builder: (sheetContext) {
      final sheetTokens = sheetContext.berrak;
      void close([T? result]) => Navigator.of(sheetContext).pop(result);
      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          MediaQuery.viewInsetsOf(sheetContext).bottom +
              MediaQuery.paddingOf(sheetContext).bottom +
              20,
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
            _ModalTitle(title),
            const SizedBox(height: 16),
            builder(sheetContext, close),
          ],
        ),
      );
    },
  );
}

class _ModalTitle extends StatelessWidget {
  const _ModalTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: context.berrak.text,
      ),
    );
  }
}
