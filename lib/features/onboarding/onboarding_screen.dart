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
import 'sign_in_panel.dart';
import 'step_dots.dart';
import 'web_welcome.dart';

/// The first launch: what a new user sees before the app, up to three steps on
/// the phone and one page on the web. The router shows it until
/// [PrefsNotifier.endOnboarding].
class OnboardingScreen extends ConsumerWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(phoneProvider) ? const _Steps() : const WebWelcome();
}

class _Steps extends ConsumerStatefulWidget {
  const _Steps();

  @override
  ConsumerState<_Steps> createState() => _StepsState();
}

class _StepsState extends ConsumerState<_Steps> {
  static const double _maxWidth = 420;
  static const double _logo = 26;

  /// What stays between the logo and a panel that needs all the room.
  static const double _gap = 12;

  /// The panel's height while its texts need no more.
  static const double _panel = 354;

  /// What a panel over the keyboard needs for a title, a field and a button.
  /// The logo goes before it gets less.
  static const double _leastPanel = 240;

  OnboardingStep _step = OnboardingStep.welcome;

  /// Whether the step was changed.
  bool _moved = false;

  /// Signing in, in the panel of the last step, once the user wanted to.
  SignInFlow? _signIn;

  @override
  void dispose() {
    _signIn?.dispose();
    super.dispose();
  }

  void _continueWithEmail() => (_signIn ??= SignInFlow(
    ref,
    onEnd: _end,
  )..addListener(() => setState(() {}))).start();

  /// While the phone asks for the permission.
  bool _asking = false;

  /// The steps this phone has something to ask in.
  List<OnboardingStep> get _steps => [
    OnboardingStep.welcome,
    if (ref.read(notificationGatewayProvider).supported) OnboardingStep.notices,
    if (ref.read(syncOfferedProvider)) OnboardingStep.sync,
  ];

  void _end() => ref.read(prefsProvider.notifier).endOnboarding();

  /// Shows the next step; the last one leads into the app.
  void _next() {
    final next = _steps.indexOf(_step) + 1;
    if (next == _steps.length) {
      _end();
    } else {
      _show(_steps[next]);
    }
  }

  /// One part back within the step, or to the step before.
  void _back() {
    if (_asking || _step == _steps.first) return;
    if (_signIn case final signIn? when signIn.open) return signIn.back();
    _show(_steps[_steps.indexOf(_step) - 1]);
  }

  void _show(OnboardingStep step) => setState(() {
    _step = step;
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

  Widget _page() {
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
      title: title,
      text: text,
      buttons: buttons,
      takesFocus: _moved,
    );
  }

  @override
  Widget build(BuildContext context) {
    final steps = _steps;
    final part = _signIn?.look();
    // The Scaffold makes room for it, and says nothing about it below.
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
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
        child: _EdgeSwipe(
          onBack: _back,
          child: LayoutBuilder(
            builder: (context, space) => _layout(
              context,
              space.maxHeight,
              keyboard: keyboard,
              steps: steps,
              part: part,
            ),
          ),
        ),
      ),
    );
  }

  Widget _layout(
    BuildContext context,
    double height, {
    required double keyboard,
    required List<OnboardingStep> steps,
    required SignInPart? part,
  }) {
    final safe = MediaQuery.paddingOf(context);
    // A short screen gives the space above the logo to the object.
    final top = math.max(safe.top + 12, height + keyboard < 700 ? 0.0 : 56.0);
    // Closer to the keyboard than to the edge of the screen.
    final bottom = math.max(20 - math.min(8, keyboard), safe.bottom + 8);
    final space = math.max(0.0, height - top - bottom);
    return TweenAnimationBuilder<double>(
      tween: Tween(end: space - _logo - _gap < _leastPanel ? 0 : 1),
      duration: context.reduceMotion ? Duration.zero : Motion.fadeOut,
      curve: Motion.ui,
      builder: (context, logo, _) {
        final room = math.max(0.0, space - _logo * logo);
        final several = steps.length > 1;
        final panel = switch (part) {
          null => _panel,
          final part => part.panelHeight,
        };
        // The panel gives up its spare height before the object goes.
        final spare = room - panel >= StepObject.minHeight;
        final minHeight = !spare
            ? 0.0
            : panel - (several ? StepPanel.header : StepPanel.noHeader);
        return Padding(
          padding: EdgeInsets.fromLTRB(
            16 + safe.left,
            top,
            16 + safe.right,
            bottom.toDouble(),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _maxWidth),
              child: Column(
                children: [
                  SizedBox(
                    height: _logo * logo,
                    child: Opacity(
                      opacity: logo,
                      child: StepLogo(
                        height: _logo,
                        white: _step == OnboardingStep.welcome,
                      ),
                    ),
                  ),
                  Expanded(child: StepObject(picture: _step.picture)),
                  StepPanel(
                    maxHeight: math.max(0, room - _gap * logo),
                    dense: 1 - logo,
                    place: 10 * steps.indexOf(_step) + (part?.place ?? 0),
                    dots: several
                        ? StepDots(
                            count: steps.length,
                            index: steps.indexOf(_step),
                          )
                        : null,
                    onBack: part?.hasArrow ?? false ? _back : null,
                    page: part == null
                        ? _PanelPage(
                            key: ValueKey(_step),
                            minHeight: minHeight,
                            child: _page(),
                          )
                        : _PanelPage(
                            key: _signIn!.pageKey,
                            minHeight: minHeight,
                            // The link at its end has some of its own.
                            bottom: part == SignInPart.email ? 9 : null,
                            child: _signIn!.page(),
                          ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A page of the panel: its space at the sides and below, and the height it
/// fills where there is enough.
class _PanelPage extends StatelessWidget {
  const _PanelPage({
    super.key,
    required this.minHeight,
    required this.child,
    double? bottom,
  }) : bottom = bottom ?? StepPanel.padding;

  final double minHeight, bottom;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      StepPanel.padding,
      0,
      StepPanel.padding,
      bottom,
    ),
    child: ConstrainedBox(
      constraints: BoxConstraints(minHeight: math.max(0, minHeight - bottom)),
      child: child,
    ),
  );
}

/// Goes back with a swipe from the edge on an iPhone. The system does that only
/// between pages, and these are one; Android's own gesture works.
class _EdgeSwipe extends StatefulWidget {
  const _EdgeSwipe({required this.onBack, required this.child});

  final VoidCallback onBack;
  final Widget child;

  @override
  State<_EdgeSwipe> createState() => _EdgeSwipeState();
}

class _EdgeSwipeState extends State<_EdgeSwipe> {
  static const double _edge = 20, _enough = 56;

  double _far = 0;

  void _moved(DragUpdateDetails details) {
    final before = _far;
    _far += details.primaryDelta!;
    // Once a swipe, however far it goes on.
    if (before < _enough && _far >= _enough) {
      _far = double.infinity;
      widget.onBack();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (Theme.of(context).platform != TargetPlatform.iOS) return widget.child;
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: _edge + MediaQuery.paddingOf(context).left,
            height: double.infinity,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              excludeFromSemantics: true,
              onHorizontalDragStart: (_) => _far = 0,
              onHorizontalDragUpdate: _moved,
            ),
          ),
        ),
      ],
    );
  }
}
