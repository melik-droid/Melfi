import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/sync/user_edits.dart';
import '../haptics.dart';
import '../tokens.dart';
import 'pressable.dart';
import '../../l10n/l10n.dart';
import '../../app/language.dart';

class ToastData {
  const ToastData({required this.id, required this.message, this.onUndo});

  final int id;
  final String message;
  final VoidCallback? onUndo;
}

/// The one toast on screen, if any.
class ToastNotifier extends Notifier<ToastData?> {
  static const _duration = Duration(milliseconds: 4500);

  Timer? _timer;
  int _nextId = 0;

  @override
  ToastData? build() {
    ref.onDispose(() => _timer?.cancel());
    return null;
  }

  void show(
    String message, {
    VoidCallback? onUndo,
    Haptic haptic = Haptic.success,
  }) {
    Haptics.play(haptic);
    _timer?.cancel();
    state = ToastData(id: _nextId++, message: message, onUndo: onUndo);
    _timer = Timer(_duration, dismiss);
  }

  /// Shows [message] with a "Geri al" that runs [undo], which may only touch
  /// the database. What another device changes until then, [undo] does not know.
  void showUndo(
    String message,
    Future<void> Function() undo, {
    Haptic haptic = Haptic.success,
  }) {
    final edits = ref.read(userEditsProvider);
    // Without an undo nobody asks whether it failed.
    final now = edits.mark()..ignore();
    show(
      message,
      haptic: haptic,
      onUndo: () => unawaited(edits.since(now, undo)),
    );
  }

  /// Says a save failed.
  void showSaveFailed() =>
      show(ref.read(l10nProvider).saveFailed, haptic: Haptic.error);

  void undo() {
    final callback = state?.onUndo;
    if (callback != null) Haptics.play(Haptic.undo);
    dismiss();
    callback?.call();
  }

  /// Takes away an undo on screen. It holds a record as it was here, and would
  /// write that over what another device has changed since.
  void dropUndo() {
    if (state?.onUndo != null) dismiss();
  }

  void dismiss() {
    _timer?.cancel();
    state = null;
  }
}

final toastProvider = NotifierProvider<ToastNotifier, ToastData?>(
  ToastNotifier.new,
);

/// Draws the toast over [child]. Put it in `MaterialApp.builder` so it sits
/// above sheets too.
class ToastHost extends ConsumerWidget {
  const ToastHost({super.key, required this.child, this.bottomOffset = 90});

  final Widget child;
  final double bottomOffset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(toastProvider);
    final media = MediaQuery.of(context);
    final reduce = context.reduceMotion;

    return Stack(
      children: [
        child,
        Positioned(
          left: 16,
          right: 16,
          bottom: math.max(
            bottomOffset + media.padding.bottom,
            media.viewInsets.bottom + 16,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 528),
              child: AnimatedSwitcher(
                duration: Motion.toast,
                switchInCurve: Motion.toastCurve,
                switchOutCurve: Motion.toastCurve.flipped,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: AnimatedBuilder(
                    animation: animation,
                    child: child,
                    // A leaving toast no longer takes taps.
                    builder: (context, child) => IgnorePointer(
                      ignoring: animation.status == AnimationStatus.reverse,
                      child: Transform.translate(
                        offset: Offset(
                          0,
                          reduce ? 0 : 16 * (1 - animation.value),
                        ),
                        child: child,
                      ),
                    ),
                  ),
                ),
                child: data == null
                    ? const SizedBox.shrink()
                    : _Toast(
                        key: ValueKey(data.id),
                        data: data,
                        onUndo: () => ref.read(toastProvider.notifier).undo(),
                      ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Toast extends StatelessWidget {
  const _Toast({super.key, required this.data, required this.onUndo});

  final ToastData data;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme.bodyMedium!;
    const radius = BorderRadius.all(Radius.circular(Radii.button));

    return Semantics(
      container: true,
      liveRegion: true,
      child: Material(
        color: context.colors.hero,
        elevation: 6,
        borderRadius: radius,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 50),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 3, 6, 3),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    data.message,
                    style: text.copyWith(color: Colors.white),
                  ),
                ),
                if (data.onUndo != null)
                  Pressable(
                    onTap: onUndo,
                    borderRadius: BorderRadius.circular(Radii.segmentThumb),
                    child: Container(
                      constraints: const BoxConstraints(
                        minHeight: 44,
                        minWidth: 44,
                      ),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF3A3D46),
                        borderRadius: BorderRadius.circular(Radii.segmentThumb),
                      ),
                      child: Text(
                        context.l10n.actionUndo,
                        style: text.copyWith(
                          color: const Color(0xFFA9BCFF),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
