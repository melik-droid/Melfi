import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/account.dart';
import '../../data/sync/sync_auth.dart';
import '../../design/design.dart';
import '../../l10n/l10n.dart';
import '../sync/keep_page.dart';
import '../sync/privacy.dart';
import '../sync/sign_in_text.dart';
import 'balanced.dart';
import 'onboarding_step.dart';

/// What signing in asks or shows during the first launch, one at a time.
enum SignInPart {
  email(1, 298),
  code(2, 262),
  reading(3, 220),
  stopped(3, 0),
  choice(3, 0);

  const SignInPart(this.place, this.panelHeight);

  /// Its order among the pages of the step. The later ones come and go by
  /// themselves, always onwards.
  final int place;

  /// The height of the phone's panel while its texts need no more.
  final double panelHeight;

  /// The other one has a button that leads out. The system's back works in all
  /// of them.
  bool get hasArrow => this != stopped;
}

/// Signing in on the pages of the first launch: which [SignInPart] is on
/// screen for the state of [signInProvider], and the ways back and out. It
/// keeps that provider alive.
class SignInFlow extends ChangeNotifier {
  SignInFlow(this._ref, {required this._onEnd}) {
    _ref.listenManual(
      signInProvider,
      (_, state) => _changed(state),
      fireImmediately: true,
    );
  }

  final WidgetRef _ref;

  /// Leads into the app, signed in or not.
  final VoidCallback _onEnd;

  /// What is in the field. It outlives the page with it.
  final address = TextEditingController();

  SignInState _state = const SignInEmail();

  /// How these stood last: a state in between leaves the page as it is.
  SignInCode? _code;
  SignInReading? _reading;
  SignInStopped? _stopped;
  SignInChoice? _choice;

  SignInPart? _part;
  var _open = false, _ended = false, _disposed = false;

  /// On the way into the app without sync, which may have to wait.
  var _leaving = false;

  /// Whether it is on screen.
  bool get open => _open;

  SignIn get _signIn => _ref.read(signInProvider.notifier);

  @override
  void dispose() {
    _disposed = true;
    address.dispose();
    super.dispose();
  }

  void _changed(SignInState state) {
    _state = state;
    switch (state) {
      case SignInDone():
        return _end();
      case SignInCode():
        _code = state;
      case SignInReading(count: > 0):
        _reading = state;
      case SignInStopped():
        _stopped = state;
      case SignInChoice():
        _choice = state;
      case _:
    }
    notifyListeners();
  }

  void _end() {
    if (_ended) return;
    _ended = true;
    _onEnd();
  }

  void start() {
    _open = true;
    notifyListeners();
  }

  /// One part back: from the address out of signing in, from any other to the
  /// address. While the device is being linked that waits, and may turn out to
  /// be the end.
  void back() {
    if (_leaving || _ended) return;
    if (_part == SignInPart.email) {
      _open = false;
      notifyListeners();
    }
    _signIn.back();
  }

  /// Into the app without sync. If the device got linked all the same, the app
  /// opens with the account's records.
  Future<void> giveUp() async {
    if (_leaving || _ended) return;
    _leaving = true;
    notifyListeners();
    await _signIn.cancel();
    if (!_disposed) _end();
  }

  void sendCode() => unawaited(_signIn.sendCode(address.text));

  void retry() => unawaited(_signIn.retry());

  /// The part for the state as it is now, or null while the user is not signing
  /// in. To be called as a frame is built: states can follow each other at
  /// once, and only the last is worth a page.
  SignInPart? look() {
    if (_leaving || _ended) return _part;
    return _part = !_open
        ? null
        : switch (_state) {
            SignInEmail() => SignInPart.email,
            SignInCode() => SignInPart.code,
            // Short, and all there is for a new account: the page that led
            // here says that something happens.
            SignInReading(count: 0) ||
            SignInChoice(busy: true) ||
            SignInDone() => _part,
            SignInReading() => SignInPart.reading,
            SignInStopped() => SignInPart.stopped,
            SignInChoice() => SignInPart.choice,
          };
  }

  /// Tells the page of the part apart from the others.
  Key get pageKey => ValueKey((
    _part,
    switch (_part) {
      SignInPart.choice => asksToStartEmpty(_choice!),
      SignInPart.stopped => _stopped!.why,
      _ => null,
    },
  ));

  /// The page of the part [look] gave, as it stands now. It does not change
  /// any more while it fades out. On the [web] its lines begin at the start.
  Widget page({bool web = false}) => switch (_part!) {
    SignInPart.email => _Email(
      flow: this,
      state: switch (_state) {
        final SignInEmail state => state,
        _ => const SignInEmail(),
      },
      web: web,
    ),
    SignInPart.code => _Code(
      state: _code!,
      opening: _state is! SignInCode,
      web: web,
    ),
    SignInPart.reading => _Reading(_reading!, web: web),
    SignInPart.stopped => _Stopped(
      flow: this,
      state: _stopped!,
      now: _state,
      leaving: _leaving,
      web: web,
    ),
    SignInPart.choice => _Choice(flow: this, state: _choice!, web: web),
  };
}

/// The drawing's colours for what lies on the panel, where the app's usual
/// lines would hardly show.
typedef _Inks = ({Color fill, Color line, Color track});

_Inks _inks(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? (
        fill: context.colors.bg,
        line: const Color(0xFF363941),
        track: context.colors.line,
      )
    : (
        fill: context.colors.card,
        line: const Color(0xFFD5D9E3),
        track: const Color(0xFFDCE1EC),
      );

/// Between the parts of a page on the web.
const double _webGap = 22;

/// The least height of a line that is a link, or takes turns with one.
const double _lineHeight = 48;

/// What is above a single row of text in it.
const double _lineTop = 13;

/// A short text in the middle of [_lineHeight]. With [onTap] all of it can be
/// tapped, and what stands for [link] is underlined; without, it is only text.
class _Line extends StatelessWidget {
  const _Line(
    this.text, {
    super.key,
    this.link,
    this.onTap,
    this.opensSite = false,
    this.live = false,
    this.problem = false,
    this.low = false,
    this.size = 15,
    required this.start,
  });

  /// The words of [link] in it, or null when [text] has none.
  final String Function(String link)? text;
  final String? link;
  final VoidCallback? onTap;

  /// It leads out of the app instead of doing something.
  final bool opensSite;
  final bool live, problem;

  /// Only as high as its text.
  final bool low;
  final double size;

  /// Begins at the start instead of being centred.
  final bool start;

  @override
  Widget build(BuildContext context) {
    final color = problem
        ? context.colors.danger
        : StepColors.of(context).muted;
    const mark = '\u0000';
    final [before, ...after] = (text ?? (link) => link)(mark).split(mark);
    final content = Container(
      constraints: BoxConstraints(minHeight: low ? 0 : _lineHeight),
      alignment: low
          ? null
          : start
          ? AlignmentDirectional.centerStart
          : Alignment.center,
      child: Balanced(
        start: start,
        child: Text.rich(
          TextSpan(
            text: before,
            children: [
              if (after.isNotEmpty)
                TextSpan(
                  text: link,
                  style: TextStyle(
                    fontWeight: problem ? FontWeight.w600 : null,
                    decoration: onTap == null ? null : TextDecoration.underline,
                    decorationColor: color,
                  ),
                ),
              for (final rest in after) TextSpan(text: rest),
            ],
          ),
          textAlign: start ? TextAlign.start : TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium!.copyWith(
            color: color,
            fontSize: size,
            height: 1.4,
            letterSpacing: 0,
            // The seconds must not push the words about.
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
    return MergeSemantics(
      child: Semantics(
        liveRegion: live,
        link: opensSite,
        child: onTap == null
            ? content
            : Pressable(
                borderRadius: BorderRadius.circular(Radii.field),
                onTap: onTap,
                child: content,
              ),
      ),
    );
  }
}

class _Email extends StatelessWidget {
  const _Email({required this.flow, required this.state, required this.web});

  /// The field and the button right below it.
  static const double _gap = 10;

  final SignInFlow flow;
  final SignInEmail state;
  final bool web;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final SignInEmail(:busy, :problem) = state;
    final send = busy ? null : flow.sendCode;
    final gap = web ? _webGap : 16.0;
    return SubmitOnEnter(
      onSubmit: send,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StepHeading(
            title: l10n.welcomeEmailTitle,
            text: problem == null
                ? l10n.welcomeEmailText
                : authProblemText(l10n, problem),
            problem: problem != null,
            live: true,
            start: web,
          ),
          SizedBox(height: gap),
          _AddressField(
            controller: flow.address,
            marked: problem is AuthBadEmail,
            onSubmit: send,
            // Where the panel scrolls, the button comes into view with it.
            below: _gap + StepButton.heightOf(context) + 24,
          ),
          const SizedBox(height: _gap),
          StepButton(
            label: busy ? l10n.signInSending : l10n.signInSend,
            onPressed: send,
          ),
          SizedBox(height: gap - 15),
          _Line(
            null,
            link: l10n.welcomePrivacy,
            onTap: () => unawaited(openPrivacy(context)),
            opensSite: true,
            size: 14,
            start: web,
          ),
        ],
      ),
    );
  }
}

class _AddressField extends StatelessWidget {
  const _AddressField({
    required this.controller,
    required this.marked,
    required this.onSubmit,
    required this.below,
  });

  final TextEditingController controller;

  /// The address is not one.
  final bool marked;
  final VoidCallback? onSubmit;

  /// How much below the field has to be on screen with it.
  final double below;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final inks = _inks(context);
    final style = Theme.of(context).textTheme.bodyLarge!.copyWith(
      color: c.text,
      fontSize: 17,
      height: 22 / 17,
      letterSpacing: 0,
      fontWeight: FontWeight.w500,
    );
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(Radii.button),
      borderSide: BorderSide(color: marked ? c.danger : color, width: 1.5),
    );
    return Semantics(
      label: context.l10n.signInEmail,
      child: TextField(
        controller: controller,
        autofocus: true,
        keyboardType: TextInputType.emailAddress,
        textInputAction: TextInputAction.send,
        autocorrect: false,
        enableSuggestions: false,
        autofillHints: const [AutofillHints.email],
        // The keyboard stays: the code is typed next.
        onEditingComplete: () {},
        onSubmitted: (_) => onSubmit?.call(),
        scrollPadding: EdgeInsets.fromLTRB(20, 20, 20, below),
        style: style,
        decoration: InputDecoration(
          hintText: context.l10n.welcomeEmailHint,
          hintStyle: style.copyWith(
            color: c.muted,
            fontWeight: FontWeight.w400,
          ),
          filled: true,
          fillColor: inks.fill,
          isDense: true,
          contentPadding: const EdgeInsets.all(16),
          enabledBorder: border(inks.line),
          focusedBorder: border(c.accent),
        ),
      ),
    );
  }
}

/// What the line below the boxes says. Each fades to the next.
enum _Says { wait, again, busy, wrong, failed }

class _Code extends ConsumerStatefulWidget {
  const _Code({required this.state, required this.opening, required this.web});

  final SignInCode state;

  /// The code was right, and the account is being looked at.
  final bool opening;
  final bool web;

  @override
  ConsumerState<_Code> createState() => _CodeState();
}

class _CodeState extends ConsumerState<_Code>
    with SingleTickerProviderStateMixin {
  /// The code in the field once it was sent, until it is edited: it can go
  /// again when it was not the code that was wrong.
  String? _code;
  bool _resending = false;
  int _clearCount = 0;

  final _lineKey = GlobalKey();

  /// Runs while the panel grows for what went wrong.
  late final AnimationController _grows = AnimationController(
    vsync: this,
    duration: Motion.fold,
  )..addListener(_followLine);

  @override
  void didUpdateWidget(_Code oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.state.problem == null || widget.state == oldWidget.state) return;
    if (context.reduceMotion) {
      _followLine();
    } else {
      _grows.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _grows.dispose();
    super.dispose();
  }

  /// On a small phone the end of the line would be out of sight.
  void _followLine() => WidgetsBinding.instance.addPostFrameCallback((_) {
    final line = _lineKey.currentContext;
    if (line == null || !line.mounted) return;
    unawaited(
      Scrollable.ensureVisible(
        line,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      ),
    );
  });

  void _submit(String code) {
    setState(() => _code = code);
    unawaited(ref.read(signInProvider.notifier).submit(code));
  }

  Future<void> _resend() async {
    setState(() => _resending = true);
    await ref.read(signInProvider.notifier).resend();
    if (!mounted) return;
    setState(() {
      _resending = false;
      // The old digits are of no use any more.
      if (ref.read(signInProvider) case SignInCode(problem: null)) {
        _code = null;
        _clearCount++;
      }
    });
  }

  /// The line below the boxes. [left] is the time until another code may be
  /// asked for.
  Widget _line(AppLocalizations l10n, Duration left) {
    final start = widget.web;
    final problem = widget.state.problem;
    final resend = left > Duration.zero ? null : () => unawaited(_resend());
    final again = resend == null
        ? _Line((_) => l10n.welcomeCodeAgainIn(minutesText(left)), start: start)
        : _Line(null, link: l10n.welcomeCodeAgain, onTap: resend, start: start);

    if (widget.opening || widget.state.busy) {
      return _Line(
        key: const ValueKey(_Says.busy),
        (_) => widget.opening
            ? l10n.signInOpening
            : _resending
            ? l10n.signInSending
            : l10n.signInChecking,
        live: true,
        start: start,
      );
    }
    if (problem is AuthWrongCode) {
      final wrong = _Line(
        l10n.welcomeCodeWrong,
        link: l10n.welcomeCodeWrongLink,
        onTap: resend,
        problem: true,
        live: true,
        low: resend == null,
        start: start,
      );
      return KeyedSubtree(
        key: const ValueKey(_Says.wrong),
        child: resend != null
            ? wrong
            : Padding(
                padding: const EdgeInsets.only(top: _lineTop),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 4,
                  children: [
                    wrong,
                    _Line(
                      (_) => l10n.welcomeCodeAgainIn(minutesText(left)),
                      low: true,
                      start: start,
                    ),
                  ],
                ),
              ),
      );
    }
    if (problem != null) {
      return Column(
        key: const ValueKey(_Says.failed),
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: _lineTop),
            child: _Line(
              (_) => authProblemText(l10n, problem),
              problem: true,
              live: true,
              low: true,
              start: start,
            ),
          ),
          if (_code case final code?)
            _Line(
              null,
              link: l10n.welcomeRetry,
              onTap: () => _submit(code),
              start: start,
            )
          else
            again,
        ],
      );
    }
    return resend == null
        ? _Line(
            key: const ValueKey(_Says.wait),
            (_) => l10n.welcomeCodeWait(minutesText(left)),
            start: start,
          )
        : KeyedSubtree(key: const ValueKey(_Says.again), child: again);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final inks = _inks(context);
    final SignInCode(:email, :resendAt, :problem) = widget.state;
    final busy = widget.opening || widget.state.busy;
    final code = _code;
    final retry =
        !busy && problem != null && problem is! AuthWrongCode && code != null
        ? () => _submit(code)
        : null;
    return SubmitOnEnter(
      onSubmit: retry,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StepHeading(
            title: l10n.welcomeCodeTitle,
            text: l10n.welcomeCodeText(email),
            start: widget.web,
          ),
          SizedBox(height: widget.web ? _webGap : 18),
          CodeField(
            label: l10n.signInCodeLabel,
            autofocus: true,
            enabled: !busy,
            error: !busy && problem is AuthWrongCode,
            clearCount: _clearCount,
            fill: inks.fill,
            line: inks.line,
            // On the web the boxes are as wide together as the buttons.
            maxBoxWidth: widget.web ? double.infinity : 46,
            onChanged: (digits) {
              if (digits != _code) setState(() => _code = null);
            },
            onDone: _submit,
          ),
          SizedBox(height: widget.web ? _webGap - _lineTop : 5),
          TimeLeft(
            key: _lineKey,
            until: resendAt,
            builder: (_, left) => StepSwap(child: _line(l10n, left)),
          ),
        ],
      ),
    );
  }
}

/// The account's records on their way.
class _Reading extends StatelessWidget {
  const _Reading(this.state, {required this.web});

  final SignInReading state;
  final bool web;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final count = state.count;
    // It can pass the total when more is stored meanwhile.
    final total = switch (state.total) {
      final total? when total >= count => total,
      _ => null,
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StepHeading(
          title: l10n.signInReading,
          text: total == null
              ? l10n.signInReadingCount(count)
              : l10n.signInReadingOf(total, count),
          live: true,
          start: web,
          takesFocus: true,
        ),
        if (total != null) ...[
          SizedBox(height: web ? _webGap : 26),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: web ? 0 : 24),
            child: _Bar(count / total),
          ),
        ],
      ],
    );
  }
}

/// How much is here. The text above says it in words.
class _Bar extends StatelessWidget {
  const _Bar(this.done);

  final double done;

  @override
  Widget build(BuildContext context) {
    const shape = StadiumBorder();
    return Container(
      key: const Key('readingBar'),
      height: 8,
      alignment: AlignmentDirectional.centerStart,
      decoration: ShapeDecoration(color: _inks(context).track, shape: shape),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: done),
        duration: context.reduceMotion ? Duration.zero : Motion.fold,
        curve: Motion.ui,
        builder: (context, done, _) => FractionallySizedBox(
          widthFactor: done,
          child: Container(
            key: const Key('readingBarDone'),
            height: 8,
            decoration: ShapeDecoration(
              color: context.colors.accent,
              shape: shape,
            ),
          ),
        ),
      ),
    );
  }
}

/// The records did not arrive, or the last step did not.
class _Stopped extends StatelessWidget {
  const _Stopped({
    required this.flow,
    required this.state,
    required this.now,
    required this.leaving,
    required this.web,
  });

  final SignInFlow flow;
  final SignInStopped state;

  /// Tells what is being done while it is tried again.
  final SignInState now;

  /// The user goes on without it. Only a step that links is waited for.
  final bool leaving;
  final bool web;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final SignInStopped(:why, :hasRecords) = state;
    final helps = why != StopReason.updateRequired;
    final busy = switch (now) {
      SignInReading() => l10n.signInOpening,
      SignInChoice() || SignInDone() => l10n.signInLinking,
      _ => null,
    };
    final retry = busy != null || leaving || !helps ? null : flow.retry;
    return SubmitOnEnter(
      onSubmit: retry,
      child: StepContent(
        title: switch (why) {
          StopReason.updateRequired => l10n.syncUpdate,
          StopReason.full => l10n.syncFull,
          StopReason.offline || StopReason.failed => l10n.welcomeStoppedTitle,
        },
        text: switch (why) {
          StopReason.offline ||
          StopReason.failed when hasRecords => l10n.welcomeStoppedText,
          _ => stopText(l10n, why),
        },
        spacing: 8,
        start: web,
        takesFocus: true,
        buttons: [
          if (helps)
            StepButton(label: busy ?? l10n.welcomeRetry, onPressed: retry),
          StepButton(
            label: l10n.welcomeSyncSkip,
            quiet: true,
            onPressed: leaving ? null : () => unawaited(flow.giveUp()),
          ),
        ],
      ),
    );
  }
}

/// Both sides have records, which is asked as in the settings.
class _Choice extends StatelessWidget {
  const _Choice({required this.flow, required this.state, required this.web});

  final SignInFlow flow;
  final SignInChoice state;
  final bool web;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StepTitle(
          asksToStartEmpty(state) ? l10n.keepEmptyTitle : l10n.keepTitle,
          start: web,
          takesFocus: true,
        ),
        const SizedBox(height: 12),
        KeepChoice(
          state,
          onGiveUp: () => unawaited(flow.giveUp()),
          giveUpLabel: l10n.welcomeSyncSkip,
        ),
      ],
    );
  }
}
