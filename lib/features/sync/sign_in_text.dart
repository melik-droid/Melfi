import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/account.dart';
import '../../data/db/providers.dart';
import '../../data/sync/sync_auth.dart';
import '../../l10n/l10n.dart';

// What the settings and the first launch both say while signing in.

/// What went wrong, and what helps.
String authProblemText(AppLocalizations l10n, AuthProblem problem) =>
    switch (problem) {
      AuthWrongCode() => l10n.authWrongCode,
      AuthOffline() => l10n.authOffline,
      AuthBadEmail() => l10n.authBadEmail,
      AuthTooMany() => l10n.authTooMany,
      AuthClosed() => l10n.authClosed,
      AuthFailed() => l10n.authFailed,
    };

/// Why it stopped behind the code, and what helps.
String stopText(AppLocalizations l10n, StopReason why) => switch (why) {
  StopReason.offline => l10n.authOffline,
  StopReason.updateRequired => l10n.syncUpdateDetail,
  StopReason.full => l10n.dataWhyFull,
  StopReason.failed => l10n.authFailed,
};

/// Where a code that did not come may be, and for as long as [left] says, when
/// another can be asked for: `… 0:42 sonra yeniden isteyebilirsin.`
String codeHint(AppLocalizations l10n, Duration left) {
  if (left <= Duration.zero) return l10n.signInCodeHint;
  return l10n.signInCodeWait(minutesText(left));
}

/// [left] as `0:42`. Rounded up, so that it never says 0:00 while there is
/// still to wait.
String minutesText(Duration left) {
  final seconds = (left.inMilliseconds / 1000).ceil();
  return '${seconds ~/ 60}:${'${seconds % 60}'.padLeft(2, '0')}';
}

/// Builds with the time left until [until], every second and once more when
/// it has come. From then on that is zero.
class TimeLeft extends ConsumerStatefulWidget {
  const TimeLeft({super.key, required this.until, required this.builder});

  final DateTime until;
  final Widget Function(BuildContext context, Duration left) builder;

  @override
  ConsumerState<TimeLeft> createState() => _TimeLeftState();
}

class _TimeLeftState extends ConsumerState<TimeLeft> {
  static const _second = Duration(seconds: 1);

  Timer? _tick;

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final left = widget.until.difference(ref.watch(clockProvider)());
    _tick?.cancel();
    if (left <= Duration.zero) return widget.builder(context, Duration.zero);
    // To the next full second, or the count would skip one now and then.
    final part = Duration(
      microseconds: left.inMicroseconds % _second.inMicroseconds,
    );
    _tick = Timer(part == Duration.zero ? _second : part, () {
      setState(() {});
    });
    return widget.builder(context, left);
  }
}
