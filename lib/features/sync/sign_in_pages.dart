import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/account.dart';
import '../../app/language.dart';
import '../../data/sync/sync_auth.dart';
import '../../design/design.dart';
import '../../l10n/l10n.dart';
import '../wallet/wallet_ui.dart';
import 'keep_page.dart';
import 'privacy.dart';
import 'sign_in_text.dart';
import 'sync_page.dart';

/// Where signing in starts. The pages after it come and go by themselves, and
/// in the end the sync page is in their place. [aboveSync] tells that it is
/// right below already.
SheetPage emailPage({bool aboveSync = false}) {
  final flow = _Flow(aboveSync: aboveSync);
  return SheetPage(
    titleOf: (l10n) => l10n.syncTitle,
    onBack: flow.leave,
    builder: (_) => _Email(flow),
  );
}

/// What is asked or shown above the e-mail page. There is one such page at
/// most.
enum _Step { code, reading, keep, startEmpty }

/// The flow opened last. If the user comes back while an earlier one still
/// waits for its end, the later one tells about it.
class _Latest {
  _Flow? flow;
}

final _latestProvider = Provider<_Latest>((ref) => _Latest());

/// One way through [signInProvider]: opens the page for each of its states,
/// and leaves it when the user goes.
///
/// It listens by itself, as covered pages do not hear of changes, and for as
/// long as leaving takes: what was about to link may still do so.
class _Flow {
  _Flow({required this.aboveSync});

  final bool aboveSync;

  /// The address, which the user comes back to change.
  final emailFocus = FocusNode(debugLabel: 'signInEmail');

  late final ProviderContainer _container;
  late final SheetController _sheet;
  late final ProviderSubscription<SignInState> _states;

  var _started = false;
  _Step? _step;

  /// Going back should lead out of all pages, not to the address.
  var _givingUp = false;

  /// The pages are gone or going.
  var _over = false;

  /// The next frame brings the page for the state.
  var _due = false;

  SignIn get _signIn => _container.read(signInProvider.notifier);

  /// Called by the e-mail page, the one that is there throughout.
  void start(BuildContext context) {
    if (_started) return;
    _started = true;
    _container = ProviderScope.containerOf(context, listen: false);
    _container.read(_latestProvider).flow = this;
    _sheet = SheetController.of(context);
    _states = _container.listen(signInProvider, (_, state) => _changed(state));
    // Before the pages have moved out of sight: nothing may link meanwhile.
    unawaited(ModalRoute.of(context)?.popped.then((_) => _end()));
    // Not at the address when an earlier flow is still on its way out.
    _changed(_container.read(signInProvider));
  }

  void dispose() {
    if (_started) _end();
    emailFocus.dispose();
  }

  /// Back from the address, out of signing in.
  void leave() {
    _end();
    _sheet.pop();
  }

  /// Back to the address, as soon as the state is.
  void back() => _signIn.back();

  /// Out of all pages, or on to the end if it can no longer be called off.
  void giveUp() {
    _givingUp = true;
    back();
  }

  void _end() {
    if (_over) return;
    _over = true;
    if (_container.read(signInProvider) is SignInDone) {
      _states.close();
      return _tell();
    }
    unawaited(_signIn.cancel().whenComplete(_states.close));
  }

  void _changed(SignInState state) {
    if (_over) {
      if (state is SignInDone) _tell();
      return;
    }
    if (_due) return;
    // States can follow each other at once, and only the last is worth a page.
    _due = true;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        _due = false;
        if (!_over) _follow(_container.read(signInProvider));
      })
      ..ensureVisualUpdate();
  }

  void _follow(SignInState state) {
    if (state is SignInDone) return _done();
    final before = _step;
    final step = _stepOf(state);
    if (step == before) return;
    if (step == null) {
      if (_givingUp) {
        _end();
        return _sheet.pop(2);
      }
      _step = null;
      _sheet.pop();
      // Not before the page is on top again.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_over) emailFocus.requestFocus();
      });
      return;
    }
    _step = step;
    final page = switch (step) {
      _Step.code => SheetPage(
        titleOf: (l10n) => l10n.signInCodeTitle,
        onBack: back,
        builder: (_) => _Code(this, state as SignInCode),
      ),
      _Step.reading => SheetPage(
        titleOf: (l10n) => l10n.syncTitle,
        onBack: back,
        builder: (_) => _Reading(this),
      ),
      _Step.keep || _Step.startEmpty => keepPage(
        state as SignInChoice,
        onBack: back,
        onGiveUp: giveUp,
      ),
    };
    before == null ? _sheet.push(page) : _sheet.replace(page);
  }

  /// The page for [state], or null for the address.
  _Step? _stepOf(SignInState state) => switch (state) {
    SignInEmail() || SignInDone() => null,
    SignInCode() => _Step.code,
    // Short, and often all there is: the page that led here shows it.
    SignInReading(count: 0) ||
    SignInChoice(busy: true) => _step ?? _Step.reading,
    SignInReading() || SignInStopped() => _Step.reading,
    SignInChoice() => asksToStartEmpty(state) ? _Step.startEmpty : _Step.keep,
  };

  void _done() {
    _over = true;
    _states.close();
    final pages = _step == null ? 1 : 2;
    aboveSync ? _sheet.pop(pages) : _sheet.replace(syncPage(), pages: pages);
    _tell();
  }

  void _tell() {
    if (_container.read(_latestProvider).flow != this) return;
    _container
        .read(toastProvider.notifier)
        .show(_container.read(l10nProvider).signInDone);
  }
}

/// What went wrong, read out as it appears.
class _Problem extends StatelessWidget {
  const _Problem(this.problem);

  final AuthProblem problem;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Text(
      authProblemText(context.l10n, problem),
      style: walletText(context, 13, color: context.colors.danger),
    ),
  );
}

class _Email extends ConsumerStatefulWidget {
  const _Email(this.flow);

  final _Flow flow;

  @override
  ConsumerState<_Email> createState() => _EmailState();
}

class _EmailState extends ConsumerState<_Email> {
  final _email = TextEditingController();

  /// How it stood last while the address was asked for.
  var _state = const SignInEmail();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    widget.flow.start(context);
  }

  @override
  void initState() {
    super.initState();
    // Left a moment ago, it still knows the address.
    if (ref.read(signInProvider) case SignInEmail(:final email)) {
      _email.text = email;
    }
  }

  @override
  void dispose() {
    widget.flow.dispose();
    _email.dispose();
    super.dispose();
  }

  void _send() =>
      unawaited(ref.read(signInProvider.notifier).sendCode(_email.text));

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = ref.watch(signInProvider);
    if (state is SignInEmail) _state = state;
    final SignInEmail(:busy, :problem) = _state;
    final badEmail = problem is AuthBadEmail;

    return SubmitOnEnter(
      onSubmit: busy ? null : _send,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.signInText, style: walletText(context, 15)),
          const SizedBox(height: 16),
          MTextField(
            label: l10n.signInEmail,
            controller: _email,
            focusNode: widget.flow.emailFocus,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.send,
            autocorrect: false,
            autofillHints: const [AutofillHints.email],
            autofocus: true,
            onSubmitted: (_) => _send(),
            errorText: badEmail ? authProblemText(l10n, problem) : null,
          ),
          const SizedBox(height: 16),
          MButton(
            label: busy ? l10n.signInSending : l10n.signInSend,
            onPressed: busy ? null : _send,
          ),
          AnimatedRows(
            items: [if (!badEmail) ?problem],
            keyOf: (_) => 'problem',
            builder: (context, problem, _) => Container(
              alignment: AlignmentDirectional.centerStart,
              padding: const EdgeInsets.only(top: 12),
              child: _Problem(problem),
            ),
          ),
          const SizedBox(height: 16),
          FormNote(l10n.signInNoPassword),
          const SizedBox(height: 4),
          const _PrivacyNote(),
        ],
      ),
    );
  }
}

/// Where the records are kept. All of it opens the page the link names, as the
/// words alone would be a small target.
class _PrivacyNote extends StatelessWidget {
  const _PrivacyNote();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final style = walletText(context, 13, color: context.colors.muted);
    const mark = '\u0000';
    final [before, after] = l10n.signInPrivacy(mark).split(mark);
    return MergeSemantics(
      child: Semantics(
        link: true,
        child: Pressable(
          borderRadius: BorderRadius.circular(6),
          onTap: () => unawaited(openPrivacy(context)),
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            alignment: AlignmentDirectional.centerStart,
            child: Text.rich(
              TextSpan(
                text: before,
                children: [
                  TextSpan(
                    text: l10n.signInPrivacyLink,
                    style: TextStyle(
                      color: context.colors.accent,
                      decoration: TextDecoration.underline,
                      decorationColor: context.colors.accent,
                    ),
                  ),
                  TextSpan(text: after),
                ],
              ),
              style: style,
            ),
          ),
        ),
      ),
    );
  }
}

/// The parts below the code, which come and go.
enum _CodePart { status, hint, retry, resend, change }

class _Code extends ConsumerStatefulWidget {
  const _Code(this.flow, this.first);

  final _Flow flow;
  final SignInCode first;

  @override
  ConsumerState<_Code> createState() => _CodeState();
}

class _CodeState extends ConsumerState<_Code> {
  /// How it stood last while the code was asked for.
  late SignInCode _state = widget.first;

  /// The code in the field once it was sent, until it is edited: it can go
  /// again when it was not the code that was wrong.
  String? _code;
  bool _resending = false;
  int _clearCount = 0;

  SignIn get _signIn => ref.read(signInProvider.notifier);

  void _submit(String code) {
    setState(() => _code = code);
    unawaited(_signIn.submit(code));
  }

  Future<void> _resend() async {
    setState(() => _resending = true);
    await _signIn.resend();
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

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = ref.watch(signInProvider);
    // Accepted; what comes after it is quick, or has a page of its own.
    final opening = state is SignInReading;
    if (state is SignInCode) _state = state;
    final SignInCode(:email, :resendAt, :problem) = _state;
    final busy = opening || _state.busy;
    final wrong = !busy && problem is AuthWrongCode;
    final code = _code;
    final retry = !busy && !wrong && problem != null && code != null
        ? () => _submit(code)
        : null;

    return SubmitOnEnter(
      onSubmit: retry,
      child: TimeLeft(
        until: resendAt,
        builder: (context, left) {
          final canResend = left == Duration.zero && !opening;
          // Each with its content, which a row that closes keeps.
          final parts = <(_CodePart, Widget)>[
            if (opening)
              (_CodePart.status, _Status(l10n.signInOpening))
            else if (busy && !_resending)
              (_CodePart.status, _Status(l10n.signInChecking))
            else if (!busy && problem != null)
              (_CodePart.status, _Problem(problem)),
            // A wrong one did arrive.
            if (!wrong || left > Duration.zero)
              (_CodePart.hint, FormNote(codeHint(l10n, left))),
            if (retry != null)
              (
                _CodePart.retry,
                MButton(label: l10n.signInRetry, onPressed: retry),
              ),
            if (canResend)
              (
                _CodePart.resend,
                MButton(
                  label: _resending ? l10n.signInSending : l10n.signInResend,
                  kind: retry == null
                      ? MButtonKind.primary
                      : MButtonKind.outline,
                  onPressed: busy ? null : () => unawaited(_resend()),
                ),
              ),
            (
              _CodePart.change,
              MButton(
                label: l10n.signInChangeEmail,
                kind: MButtonKind.outline,
                onPressed: widget.flow.back,
              ),
            ),
          ];

          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.signInCodeSent(email), style: walletText(context, 15)),
              const SizedBox(height: 16),
              CodeField(
                label: l10n.signInCodeLabel,
                autofocus: true,
                enabled: !busy,
                error: wrong,
                clearCount: _clearCount,
                onChanged: (digits) {
                  if (digits != _code) setState(() => _code = null);
                },
                onDone: _submit,
              ),
              AnimatedRows(
                items: parts,
                keyOf: (part) => part.$1,
                builder: (context, part, _) => Container(
                  alignment: AlignmentDirectional.centerStart,
                  padding: EdgeInsets.only(
                    top: switch (part.$1) {
                      _CodePart.status || _CodePart.hint => 12,
                      _ => 16,
                    },
                  ),
                  child: part.$2,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// What is being done, read out as it changes.
class _Status extends StatelessWidget {
  const _Status(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Semantics(liveRegion: true, child: FormNote(text));
}

/// The records on their way, and what to do when they do not arrive.
class _Reading extends ConsumerStatefulWidget {
  const _Reading(this.flow);

  final _Flow flow;

  @override
  ConsumerState<_Reading> createState() => _ReadingState();
}

class _ReadingState extends ConsumerState<_Reading> {
  SignInState _state = const SignInReading();
  bool _givingUp = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = ref.watch(signInProvider);
    // The others have pages of their own, or are the end.
    if (state is SignInReading ||
        state is SignInStopped ||
        state is SignInChoice && state.busy) {
      _state = state;
    }
    final stopped = switch (_state) {
      SignInStopped(:final offline) =>
        offline ? const AuthOffline() : const AuthFailed(),
      _ => null,
    };
    final (title, detail) = switch (_state) {
      SignInReading(:final count, :final total) when count > 0 => (
        l10n.signInReading,
        // It can pass the total when more is stored meanwhile.
        total == null || count > total
            ? l10n.signInReadingCount(count)
            : l10n.signInReadingOf(total, count),
      ),
      SignInChoice() => (l10n.signInLinking, null),
      _ => (l10n.signInOpening, null),
    };
    void retry() => unawaited(ref.read(signInProvider.notifier).retry());

    return SubmitOnEnter(
      onSubmit: stopped == null ? null : retry,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            container: true,
            liveRegion: true,
            child: stopped != null
                ? Text(
                    authProblemText(l10n, stopped),
                    style: walletText(context, 15),
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: walletText(context, 17, weight: FontWeight.w600),
                      ),
                      if (detail != null) ...[
                        const SizedBox(height: 4),
                        FormNote(detail),
                      ],
                    ],
                  ),
          ),
          AnimatedRows(
            items: [if (stopped != null) 'retry'],
            keyOf: (item) => item,
            builder: (context, _, _) => Padding(
              padding: const EdgeInsets.only(top: 16),
              child: MButton(label: l10n.signInRetry, onPressed: retry),
            ),
          ),
          const SizedBox(height: 16),
          MButton(
            label: l10n.signInGiveUp,
            kind: MButtonKind.ghost,
            wrap: true,
            onPressed: _givingUp
                ? null
                : () {
                    // It may have to wait for the step that links.
                    setState(() => _givingUp = true);
                    widget.flow.giveUp();
                  },
          ),
        ],
      ),
    );
  }
}
