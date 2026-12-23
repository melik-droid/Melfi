import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../app/sync_config.dart';
import '../../design/design.dart';
import '../../l10n/l10n.dart';
import 'onboarding_step.dart';
import 'sign_in_panel.dart';

/// The first launch on the web: one page with what the phone says in its first
/// step and asks in its last. Signing in takes the place of the text.
class WebWelcome extends ConsumerStatefulWidget {
  const WebWelcome({super.key});

  @override
  ConsumerState<WebWelcome> createState() => _WebWelcomeState();
}

class _WebWelcomeState extends ConsumerState<WebWelcome> {
  /// The narrowest window with the text beside the object.
  static const double _wide = 900;
  static const double _edge = 20;
  static const double _logo = 28;

  /// The buttons, the field and what is around them.
  static const double _form = 340;

  /// In one column.
  static const double _column = 560;

  /// Free on both sides of what can slide or have a focus ring.
  static const double _margin = 20;

  /// Keeps what was typed when the window becomes wide or narrow.
  final _pages = GlobalKey();

  /// Signing in, once the user wanted to.
  SignInFlow? _signIn;

  @override
  void dispose() {
    _signIn?.dispose();
    super.dispose();
  }

  void _end() => ref.read(prefsProvider.notifier).endOnboarding();

  void _continueWithEmail() => (_signIn ??= SignInFlow(
    ref,
    onEnd: _end,
  )..addListener(() => setState(() {}))).start();

  Widget _text({required double titleSize}) {
    final l10n = context.l10n;
    final sync = ref.read(syncOfferedProvider);
    final next = sync ? _continueWithEmail : _end;
    return SubmitOnEnter(
      onSubmit: next,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StepHeading.large(
            title: l10n.welcomeTitle,
            text: sync
                ? '${l10n.welcomeText} ${l10n.welcomeWebSync}'
                : l10n.welcomeText,
            titleSize: titleSize,
            // Back from signing in.
            takesFocus: _signIn != null,
          ),
          const SizedBox(height: 32),
          _narrowed(
            Column(
              spacing: 10,
              children: [
                StepButton(
                  label: sync ? l10n.welcomeSyncEmail : l10n.welcomeStart,
                  onPressed: next,
                ),
                if (sync)
                  StepButton(
                    label: l10n.welcomeSyncSkip,
                    quiet: true,
                    onPressed: _end,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// As wide as drawn, or as the column on a phone's browser.
  static Widget _narrowed(Widget child) => LayoutBuilder(
    builder: (context, space) => Align(
      alignment: AlignmentDirectional.centerStart,
      heightFactor: 1,
      child: SizedBox(
        width: space.maxWidth < _form * 1.2 ? space.maxWidth : _form,
        child: child,
      ),
    ),
  );

  /// What stands beside or below the object, with [_margin] at its sides.
  Widget _content({required double titleSize, required bool beside}) {
    final part = _signIn?.look();
    final arrow = part?.hasArrow ?? false;
    final top = EdgeInsets.only(
      top: beside
          // As much as the target of the link at the end adds below it.
          ? (arrow && part != SignInPart.choice ? 13 : 0)
          // The arrow brings its own space.
          : (arrow ? 0 : 16),
    );
    return StepPages(
      key: _pages,
      place: part?.place ?? 0,
      page: part == null
          ? Padding(
              key: const ValueKey('text'),
              padding: top + const EdgeInsets.symmetric(horizontal: _margin),
              child: _text(titleSize: titleSize),
            )
          : Padding(
              key: _signIn!.pageKey,
              padding: top,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (arrow)
                    Padding(
                      // The arrow itself is in line with the text.
                      padding: const EdgeInsetsDirectional.only(
                        start: _margin - 16,
                        bottom: 18,
                      ),
                      child: StepBack(onPressed: _signIn!.back),
                    ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: _margin),
                    child: _narrowed(_signIn!.page(web: true)),
                  ),
                ],
              ),
            ),
    );
  }

  /// The object on cobalt, in both themes.
  Widget _picture() => LayoutBuilder(
    builder: (context, space) => AnimatedOpacity(
      opacity: space.maxHeight < StepObject.minHeight ? 0 : 1,
      duration: context.reduceMotion ? Duration.zero : Motion.fadeOut,
      curve: Motion.ui,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: space.maxWidth * 0.05),
        decoration: BoxDecoration(
          color: StepColors.cobalt.bg,
          borderRadius: const BorderRadius.all(Radius.circular(32)),
        ),
        child: StepObject(
          picture: OnboardingStep.welcome.picture,
          maxSize: 720,
        ),
      ),
    ),
  );

  Widget _beside(Size space) {
    // As drawn at 1280, and in proportion elsewhere.
    final share = (space.width - 2 * _edge) / 1240;
    return Padding(
      padding: const EdgeInsets.all(_edge),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(width: math.min(800, 600 * share), child: _picture()),
          SizedBox(width: math.min(96, 96 * share) - _margin),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: _margin),
                    child: StepLogo(height: _logo),
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, box) => SingleChildScrollView(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: box.maxHeight,
                            maxWidth: 464 + 2 * _margin,
                          ),
                          child: Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: _content(titleSize: 40, beside: true),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _below(Size space) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: _column + 2 * _edge),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: _edge),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: _edge),
              child: StepLogo(height: _logo),
            ),
            const SizedBox(height: 20),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: _edge),
                child: SizedBox(width: double.infinity, child: _picture()),
              ),
            ),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: math.max(0, space.height - 2 * _edge - _logo - 20),
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(top: 12, bottom: 4),
                child: _content(
                  titleSize: space.width < _column ? 32 : 40,
                  beside: false,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final colors = StepColors.themed(context, onPage: true);
    return Scaffold(
      backgroundColor: colors.bg,
      body: StepColorScope(
        colors: colors,
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, box) {
              final space = box.biggest;
              return space.width < _wide ? _below(space) : _beside(space);
            },
          ),
        ),
      ),
    );
  }
}
