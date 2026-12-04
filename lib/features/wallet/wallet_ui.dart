import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../core/format/money.dart';
import '../../design/design.dart';

/// Which of the web's two panes a Cüzdan part draws: the main area holds the
/// list or the open card, the side column the figures (and the deck).
enum WalletPane { main, side }

/// A text style from the theme's body text.
TextStyle walletText(
  BuildContext context,
  double size, {
  FontWeight? weight,
  Color? color,
}) => Theme.of(context).textTheme.bodyMedium!.copyWith(
  fontSize: size,
  fontWeight: weight,
  color: color ?? context.colors.text,
  letterSpacing: size >= 24 ? -size * 0.03 : null,
);

/// A small muted label over a large number.
class Figure extends StatelessWidget {
  const Figure({
    super.key,
    required this.label,
    required this.value,
    this.size = 26,
    this.color,
    this.end = false,
  });

  final String label;
  final String value;
  final double size;
  final Color? color;
  final bool end;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: end ? CrossAxisAlignment.end : CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(label, style: walletText(context, 12, color: context.colors.muted)),
      const SizedBox(height: 2),
      // Amounts shrink rather than lose digits.
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: end
            ? AlignmentDirectional.centerEnd
            : AlignmentDirectional.centerStart,
        child: RollingFigure(
          value,
          style: walletText(
            context,
            size,
            weight: FontWeight.w600,
            color: color,
          ),
        ),
      ),
    ],
  );
}

/// A rounded progress bar; [share] is clamped to 0–1 and eases smoothly on
/// value or color changes.
class ShareBar extends StatelessWidget {
  const ShareBar({
    super.key,
    required this.share,
    required this.color,
    this.height = 8,
    this.track,
  });

  final double share;
  final Color color;
  final double height;

  /// Behind the filled part; the surface colour unless given.
  final Color? track;

  @override
  Widget build(BuildContext context) {
    final target = share.clamp(0.0, 1.0).toDouble();
    final reduce = context.reduceMotion;
    final fillDuration = reduce
        ? Duration.zero
        : const Duration(milliseconds: 380);
    final colorDuration = reduce
        ? Duration.zero
        : const Duration(milliseconds: 220);

    return ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: Container(
        key: const Key('shareTrack'),
        height: height,
        color: track ?? context.colors.surface,
        alignment: AlignmentDirectional.centerStart,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(end: target),
          duration: fillDuration,
          curve: Motion.curve,
          builder: (context, value, child) => FractionallySizedBox(
            widthFactor: value.clamp(0.0, 1.0),
            child: child,
          ),
          child: AnimatedContainer(
            key: const Key('shareFill'),
            duration: colorDuration,
            curve: Curves.easeOut,
            color: color,
          ),
        ),
      ),
    );
  }
}

/// The first letter of [name] on a soft tile.
class LetterTile extends StatelessWidget {
  const LetterTile(this.name, {super.key});

  final String name;

  @override
  Widget build(BuildContext context) {
    final first = name.trim().isEmpty ? '?' : name.trim().characters.first;
    final letter = switch (first) {
      'i' => 'İ',
      'ı' => 'I',
      _ => first.toUpperCase(),
    };
    return ExcludeSemantics(
      child: Container(
        width: 38,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: context.colors.surface,
          borderRadius: BorderRadius.circular(Radii.field),
        ),
        child: Text(
          letter,
          style: walletText(
            context,
            15,
            weight: FontWeight.w600,
            color: context.colors.ink2,
          ),
        ),
      ),
    );
  }
}

/// A short muted note under a form.
class FormNote extends StatelessWidget {
  const FormNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: walletText(context, 13, color: context.colors.muted));
}

/// Shows [message] with a "Geri al" that runs [undo].
/// Takes the notifier, not a ref: callers read it before awaiting, since
/// their widget may be gone by the time the save finishes.
void undoToast(
  ToastNotifier toast,
  String message,
  Future<void> Function() undo, {
  Haptic haptic = Haptic.success,
}) => toast.show(message, haptic: haptic, onUndo: () => unawaited(undo()));

/// Says a save failed.
void failedToast(ToastNotifier toast) =>
    toast.show('Kaydedilemedi.', haptic: Haptic.error);

/// Reads a typed amount; blank is [blank]. Returns `(value, ok)`.
(int?, bool) readAmount(String text, {int? blank}) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return (blank, true);
  final value = parseMoney(trimmed);
  return (value, value != null);
}

/// What an amount field starts with: the value as typed, or nothing while
/// amounts are hidden, so no digit shows.
String amountPrefill(int? kurus, AppPrefs prefs) =>
    kurus == null || prefs.hideAmounts ? '' : moneyInput(kurus);

/// The hint for an amount field holding [kurus]: `₺•••` while it is hidden.
String? amountHint(int? kurus, AppPrefs prefs, String? otherwise) =>
    kurus != null && prefs.hideAmounts ? '₺•••' : otherwise;

/// What a blank amount field means: the hidden current value, else [blank].
int? blankMeans(int? current, AppPrefs prefs, int? blank) =>
    prefs.hideAmounts && current != null ? current : blank;
