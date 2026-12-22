import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/platform.dart';
import '../../app/prefs.dart';
import '../../app/sync_config.dart';
import '../../data/platform/notification_gateway.dart';
import '../../design/design.dart';
import '../../l10n/l10n.dart';
import '../notices/notice_sync.dart';
import 'onboarding_step.dart';
import 'step_dots.dart';

/// The first launch: what a new user sees before the app, up to three steps.
/// The router shows it until [PrefsNotifier.endOnboarding].
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  static const double _maxWidth = 420;
  static const double _logo = 26;

  /// What stays between the logo and a panel that needs all the room.
  static const double _gap = 12;

  /// The panel's height while its texts need no more.
  static const double _panel = 354;

  OnboardingStep _step = OnboardingStep.welcome;

  /// Whether the last change went forward, and whether there was one.
  bool _forward = true, _moved = false;

  /// While the phone asks for the permission.
  bool _asking = false;

  /// The steps this device has something to ask in. The web has no
  /// notifications.
  List<OnboardingStep> get _steps => [
    OnboardingStep.welcome,
    if (ref.read(phoneProvider)) ...[
      if (ref.read(notificationGatewayProvider).supported)
        OnboardingStep.notices,
      if (ref.read(syncOfferedProvider)) OnboardingStep.sync,
    ],
  ];

  /// Shows the next step; the last one leads into the app.
  void _next() {
    final next = _steps.indexOf(_step) + 1;
    if (next == _steps.length) {
      ref.read(prefsProvider.notifier).endOnboarding();
    } else {
      _show(_steps[next], forward: true);
    }
  }

  void _back() {
    if (_asking) return;
    _show(_steps[_steps.indexOf(_step) - 1], forward: false);
  }

  void _show(OnboardingStep step, {required bool forward}) => setState(() {
    _step = step;
    _forward = forward;
    _moved = true;
  });

  /// Goes on whatever the user or the phone says. The app does not ask by
  /// itself again.
  Future<void> _answerNotices({required bool allow}) async {
    if (_asking) return;
    _asking = true;
    final gateway = ref.read(notificationGatewayProvider);
    try {
      await ref.read(noticesAskedProvider)();
      if (allow) await gateway.requestPermission();
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack, library: 'melfi'),
      );
    }
    _asking = false;
    if (mounted) _next();
  }

  /// The e-mail and the code will be asked for in this panel too.
  void _continueWithEmail() {}

  Widget _page(double minHeight) {
    final l10n = context.l10n;
    final (title, text, buttons) = switch (_step) {
      OnboardingStep.welcome => (
        l10n.welcomeTitle,
        l10n.welcomeText,
        [StepButton(label: l10n.welcomeStart, onPressed: _next)],
      ),
      OnboardingStep.notices => (
        l10n.welcomeNoticesTitle,
        l10n.welcomeNoticesText,
        [
          StepButton(
            label: l10n.welcomeNoticesAllow,
            onPressed: () => _answerNotices(allow: true),
          ),
          StepButton(
            label: l10n.welcomeNoticesSkip,
            quiet: true,
            onPressed: () => _answerNotices(allow: false),
          ),
        ],
      ),
      OnboardingStep.sync => (
        l10n.welcomeSyncTitle,
        l10n.welcomeSyncText,
        [
          StepButton(
            label: l10n.welcomeSyncEmail,
            onPressed: _continueWithEmail,
          ),
          StepButton(
            label: l10n.welcomeSyncSkip,
            quiet: true,
            onPressed: _next,
          ),
        ],
      ),
    };
    return StepContent(
      key: ValueKey(_step),
      title: title,
      text: text,
      buttons: buttons,
      minHeight: minHeight,
      takesFocus: _moved,
    );
  }

  @override
  Widget build(BuildContext context) {
    final steps = _steps;
    final several = steps.length > 1;
    return PopScope(
      canPop: _step == steps.first,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: TweenAnimationBuilder<StepColors>(
        tween: StepColorsTween(
          end: _step == OnboardingStep.welcome
              ? StepColors.cobalt
              : StepColors.themed(context),
        ),
        duration: context.reduceMotion ? Duration.zero : Motion.fold,
        curve: Motion.ui,
        builder: (context, colors, child) => StatusBarIcons(
          on: colors.bg,
          child: Scaffold(
            backgroundColor: colors.bg,
            body: StepColorScope(colors: colors, child: child!),
          ),
        ),
        child: LayoutBuilder(
          builder: (context, space) {
            final safe = MediaQuery.paddingOf(context);
            // A short screen gives the space above the logo to the object.
            final top = math.max(safe.top + 12, space.maxHeight < 700 ? 0 : 56);
            final bottom = math.max(20, safe.bottom + 8);
            final room = math.max(0.0, space.maxHeight - top - _logo - bottom);
            // The panel gives up its spare height before the object goes.
            final spare = room - _panel >= StepObject.minSize;
            return Padding(
              padding: EdgeInsets.fromLTRB(
                16 + safe.left,
                top.toDouble(),
                16 + safe.right,
                bottom.toDouble(),
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: _maxWidth),
                  child: Column(
                    children: [
                      _Logo(white: _step == OnboardingStep.welcome),
                      Expanded(child: StepObject(picture: _step.picture)),
                      StepPanel(
                        maxHeight: math.max(0, room - _gap),
                        forward: _forward,
                        header: several
                            ? StepDots(
                                count: steps.length,
                                index: steps.indexOf(_step),
                              )
                            : null,
                        page: _page(
                          spare
                              ? _panel -
                                    2 * StepPanel.padding -
                                    (several
                                        ? StepDots.height + StepPanel.gap
                                        : 0)
                              : 0,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// The logo, white on cobalt and in the theme's colours elsewhere.
class _Logo extends StatelessWidget {
  const _Logo({required this.white});

  final bool white;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    Widget logo(String theme, {required bool shown, Color? color}) =>
        AnimatedOpacity(
          opacity: shown ? 1 : 0,
          duration: context.reduceMotion ? Duration.zero : Motion.fold,
          curve: Motion.ui,
          child: Image.asset(
            'assets/brand/lockup-$theme.png',
            height: _OnboardingScreenState._logo,
            color: color,
            excludeFromSemantics: true,
          ),
        );
    return Semantics(
      image: true,
      label: context.l10n.appName,
      child: Stack(
        children: [
          logo('light', shown: white, color: StepColors.cobalt.text),
          logo(dark ? 'dark' : 'light', shown: !white),
        ],
      ),
    );
  }
}
