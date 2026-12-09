import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../app/today.dart';
import '../../data/db/database.dart';
import '../../data/repos/moves_repo.dart';
import '../../data/repos/wallet_settings.dart';
import '../../design/design.dart';
import '../../domain/ledger.dart';
import '../../domain/quick_entry.dart';
import '../ledger/entry_sheet.dart';
import '../ledger/ledger_model.dart';
import '../ledger/save_entry.dart';
import '../wallet/wallet_model.dart';
import '../wallet/wallet_ui.dart';
import '../../l10n/l10n.dart';

final _openDialogs = Expando<bool>();

/// Opens the quick-add dialog: one typed line becomes an expense. Does
/// nothing when it already shows.
void openQuickAdd(BuildContext context) {
  final navigator = Navigator.of(context, rootNavigator: true);
  if (_openDialogs[navigator] ?? false) return;
  _openDialogs[navigator] = true;
  unawaited(
    navigator
        .push<void>(_QuickAddRoute(context.l10n.actionClose))
        .whenComplete(() => _openDialogs[navigator] = false),
  );
}

class _QuickAddRoute extends PopupRoute<void> {
  _QuickAddRoute(this.closeLabel);

  final String closeLabel;

  @override
  Color get barrierColor => const Color(0x73000000); // black at 45 %

  @override
  bool get barrierDismissible => true;

  @override
  String get barrierLabel => closeLabel;

  @override
  Duration get transitionDuration => Motion.press;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => FadeTransition(
    opacity: animation,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 96, 16, 16),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 580),
          child: Semantics(
            scopesRoute: true,
            namesRoute: true,
            explicitChildNodes: true,
            label: context.l10n.addExpense,
            child: const _QuickAdd(),
          ),
        ),
      ),
    ),
  );
}

/// A typed line that can be saved.
class _Quick {
  const _Quick({
    required this.entry,
    required this.draft,
    required this.category,
    required this.payee,
    required this.statementDay,
    required this.problem,
  });

  final QuickEntry entry;
  final EntryDraft draft;
  final Category category;
  final QuickPayee payee;
  final int? statementDay;
  final String? problem;
}

/// A field that paints the parts of the line the parser recognised.
class _LineController extends TextEditingController {
  _LineController(this.tokensOf);

  final List<QuickToken> Function(String text) tokensOf;

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final c = context.colors;
    final value = text;
    final tokens = tokensOf(value);
    if (tokens.isEmpty || value.isEmpty) {
      return super.buildTextSpan(
        context: context,
        style: style,
        withComposing: withComposing,
      );
    }
    TextStyle mark(QuickTokenKind kind) {
      final (ink, background) = switch (kind) {
        QuickTokenKind.amount => (c.accent, c.accentSoft),
        QuickTokenKind.payee => (c.income, c.incomeSoft),
        QuickTokenKind.installments ||
        QuickTokenKind.day => (c.ink2, c.surface),
      };
      return TextStyle(color: ink, backgroundColor: background);
    }

    final spans = <InlineSpan>[];
    var at = 0;
    for (final token in tokens) {
      if (token.start < at || token.end > value.length) continue;
      if (token.start > at) {
        spans.add(TextSpan(text: value.substring(at, token.start)));
      }
      spans.add(
        TextSpan(
          text: value.substring(token.start, token.end),
          style: mark(token.kind),
        ),
      );
      at = token.end;
    }
    if (at < value.length) spans.add(TextSpan(text: value.substring(at)));
    return TextSpan(style: style, children: spans);
  }
}

class _QuickAdd extends ConsumerStatefulWidget {
  const _QuickAdd();

  @override
  ConsumerState<_QuickAdd> createState() => _QuickAddState();
}

class _QuickAddState extends ConsumerState<_QuickAdd> {
  late final _line = _LineController(_tokens);

  /// Set once the line was saved, so a second Enter does nothing.
  bool _ran = false;

  List<QuickPayee> _payees(Wallet wallet) => [
    for (final c in wallet.cards)
      QuickPayee(
        key: PaymentRef(PaymentKind.card, c.card.id).encode(),
        name: c.card.name,
        isCard: true,
      ),
    for (final a in wallet.accounts)
      QuickPayee(
        key: PaymentRef(PaymentKind.account, a.account.id).encode(),
        name: a.account.name,
        isCard: false,
      ),
  ];

  List<QuickToken> _tokens(String text) {
    final wallet = ref.read(walletProvider).value;
    if (wallet == null) return const [];
    return parseQuickEntry(text, _payees(wallet))?.tokens ?? const [];
  }

  @override
  void dispose() {
    _line.dispose();
    super.dispose();
  }

  _Quick? _quick(Wallet? wallet, List<Category>? categories) {
    if (wallet == null || categories == null) return null;
    final payees = _payees(wallet);
    final entry = parseQuickEntry(_line.text, payees);
    if (entry == null) return null;
    final key = entry.payeeKey ?? wallet.defaultPayment.encode();
    final payee = payees.where((p) => p.key == key).firstOrNull;
    final expense = [
      for (final c in categories)
        if (c.kind == EntryKind.expense.name) c,
    ];
    final category =
        guessCategory(entry.note, expense) ??
        expense.where((c) => c.isFallback).firstOrNull ??
        expense.firstOrNull;
    if (payee == null || category == null) return null;
    final payment = PaymentRef.parse(payee.key)!;
    final today = ref.read(todayProvider);
    return _Quick(
      entry: entry,
      category: category,
      payee: payee,
      statementDay: wallet.cards
          .where((c) => payee.isCard && c.card.id == payment.id)
          .firstOrNull
          ?.card
          .statementDay,
      problem: quickProblem(context.l10n, entry, payee),
      draft: EntryDraft(
        kind: EntryKind.expense,
        amountKurus: entry.amountKurus,
        // DateTime() carries a day below one into the month before.
        date: DateTime(today.year, today.month, today.day - entry.daysAgo),
        note: entry.note.isEmpty ? null : entry.note,
        categoryId: category.id,
        payment: payment,
        installments: entry.installments,
      ),
    );
  }

  Future<void> _save(_Quick quick) async {
    if (_ran || quick.problem != null) return;
    _ran = true;
    final toast = ref.read(toastProvider.notifier);
    final navigator = Navigator.of(context, rootNavigator: true);
    final route = ModalRoute.of(context);
    try {
      await saveEntry(ref, quick.draft, statementDay: quick.statementDay);
    } catch (_) {
      _ran = false;
      failedToast(toast);
      return;
    }
    // Escape may have closed the dialog while the record was written.
    if (route != null && route.isCurrent) navigator.pop();
  }

  /// Hands over to the full sheet, for what one line cannot say.
  void _detailed() {
    final navigator = Navigator.of(context, rootNavigator: true);
    navigator.pop();
    openEntry(navigator.context);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final prefs = ref.watch(prefsProvider);
    ref.watch(todayProvider);
    final quick = _quick(
      ref.watch(walletProvider).value,
      ref.watch(categoriesProvider).value,
    );
    void submit() {
      if (quick != null) unawaited(_save(quick));
    }

    KeyEventResult onKey(FocusNode node, KeyEvent event) {
      if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
        return KeyEventResult.ignored;
      }
      final key = event.logicalKey;
      if (key == LogicalKeyboardKey.enter ||
          key == LogicalKeyboardKey.numpadEnter) {
        // A button reached with Tab acts for itself, and only itself.
        if (FocusManager.instance.primaryFocus?.context
                ?.findAncestorStateOfType<EditableTextState>() ==
            null) {
          return KeyEventResult.ignored;
        }
        if (event is KeyDownEvent) submit();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    final problem = quick?.problem;
    return Material(
      key: const Key('quickAdd'),
      color: c.card,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.card),
        side: BorderSide(color: c.line),
      ),
      child: Focus(
        canRequestFocus: false,
        onKeyEvent: onKey,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                context.l10n.addExpense,
                style: walletText(context, 12, color: c.muted),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _line,
                autofocus: true,
                style: walletText(context, 20),
                textInputAction: TextInputAction.done,
                // The key handler above acts; this keeps the focus here.
                onEditingComplete: submit,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: context.l10n.quickAddHint,
                  hintStyle: walletText(context, 20, color: c.muted),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 6),
                ),
              ),
              const SizedBox(height: 10),
              if (quick != null)
                Wrap(
                  key: const Key('quickPreview'),
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final tag in [
                      prefs.money(quick.entry.amountKurus),
                      if (quick.entry.note.isNotEmpty) quick.entry.note,
                      quick.category.name,
                      quick.payee.name,
                      if (quick.entry.installments > 1)
                        context.l10n.installmentCount(quick.entry.installments),
                      if (quick.entry.daysAgo > 0) context.l10n.yesterday,
                    ])
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: c.surface,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(tag, style: walletText(context, 12)),
                      ),
                  ],
                )
              else
                Text(
                  context.l10n.quickAddEmpty,
                  style: walletText(context, 12, color: c.muted),
                ),
              if (problem != null) ...[
                const SizedBox(height: 8),
                Text(
                  problem,
                  style: walletText(context, 12, color: c.dangerBar),
                ),
              ],
              const SizedBox(height: 12),
              Divider(height: 1, thickness: 1, color: c.line),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      context.l10n.quickAddKeys,
                      style: walletText(context, 12, color: c.muted),
                    ),
                  ),
                  MButton(
                    label: context.l10n.quickAddDetailed,
                    kind: MButtonKind.ghost,
                    expand: false,
                    onPressed: _detailed,
                  ),
                  const SizedBox(width: 8),
                  MButton(
                    label: context.l10n.quickAddAdd,
                    expand: false,
                    onPressed: quick != null && problem == null ? submit : null,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
