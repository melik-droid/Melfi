import 'dart:async';

import 'package:flutter/services.dart';

/// What the user should feel. Screens name the event; only [Haptics] knows
/// which vibration it is.
enum Haptic {
  /// A keypad key.
  key,

  /// A choice changed: a segment, tile, day, tab or switch.
  select,

  /// Something was saved.
  success,

  /// Something was deleted or archived.
  warning,

  /// A save failed or a form has a mistake.
  error,

  /// An action was taken back.
  undo,

  /// Something crossed a threshold or was picked up to drag.
  grab,

  /// A sheet was sent away by the user: the close button, the backdrop, the
  /// back button or a fling.
  dismiss,
}

/// The one place that vibrates the phone.
abstract final class Haptics {
  /// Follows the "Dokunsal geri bildirim" setting.
  static bool enabled = true;

  static void play(Haptic haptic) {
    if (!enabled) return;
    unawaited(switch (haptic) {
      Haptic.key ||
      Haptic.undo ||
      Haptic.dismiss => HapticFeedback.lightImpact(),
      Haptic.select => HapticFeedback.selectionClick(),
      Haptic.success => HapticFeedback.successNotification(),
      Haptic.warning => HapticFeedback.warningNotification(),
      Haptic.error => HapticFeedback.errorNotification(),
      Haptic.grab => HapticFeedback.mediumImpact(),
    });
  }
}
