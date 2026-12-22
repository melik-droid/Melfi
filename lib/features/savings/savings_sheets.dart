import 'package:drift/drift.dart' show DataClass;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../app/today.dart';
import '../../data/db/database.dart';
import '../../data/repos/savings_repo.dart';
import '../../data/sync/user_edits.dart';
import '../../design/design.dart';
import '../../domain/savings.dart';
import '../../l10n/l10n.dart';
import '../wallet/wallet_model.dart';
import '../wallet/wallet_ui.dart';
import 'buy.dart';
import 'savings_model.dart';
import 'savings_tiles.dart';

const _amountKeyboard = TextInputType.numberWithOptions(decimal: true);

SavingsData? _data(BuildContext context) => ProviderScope.containerOf(
  context,
  listen: false,
).read(savingsProvider).value;

String _nameOf(SavingsData? data, TargetRef t) => switch (t) {
  GoalRef(:final id) =>
    data?.goals.where((g) => g.goal.id == id).firstOrNull?.goal.name ?? '',
  ItemRef(:final id) =>
    data?.items.where((i) => i.item.id == id).firstOrNull?.item.name ?? '',
};

/// Opens the new wish item form.
void openAddWish(BuildContext context) => showMelfiSheet<void>(
  context,
  SheetPage(
    titleOf: (l10n) => l10n.savingsAddWish,
    builder: (_) => const _TargetForm(goal: false),
  ),
);

/// Opens the new goal form.
void openAddGoal(BuildContext context) => showMelfiSheet<void>(
  context,
  SheetPage(
    titleOf: (l10n) => l10n.savingsAddGoal,
    builder: (_) => const _TargetForm(goal: true),
  ),
);

/// The form to edit a goal or a wish item.
SheetPage editTargetPage(TargetRef target) => SheetPage(
  titleOf: (l10n) =>
      target is GoalRef ? l10n.savingsEditGoal : l10n.savingsEditWish,
  builder: (_) => _TargetForm(goal: target is GoalRef, editing: target),
);

/// Opens the form to edit a goal or a wish item.
void openEditTarget(BuildContext context, TargetRef target) =>
    showMelfiSheet<void>(context, editTargetPage(target));

/// Opens a goal's or wish item's detail; a side panel on the web.
void openTargetDetail(BuildContext context, TargetRef target) =>
    showMelfiSheet<void>(
      context,
      SheetPage(
        title: _nameOf(_data(context), target),
        placement: SheetPlacement.panel,
        builder: (_) => _TargetDetail(target),
      ),
    );

/// Setting money aside for [target].
SheetPage setAsidePage(TargetRef target) => SheetPage(
  titleOf: (l10n) => l10n.savingsSetAsideTitle,
  builder: (_) => _MoneyForm(target, takeBack: false),
);

/// Taking money back from [target].
SheetPage takeBackPage(TargetRef target) => SheetPage(
  titleOf: (l10n) => l10n.savingsTakeBackTitle,
  builder: (_) => _MoneyForm(target, takeBack: true),
);

/// Opens the set-aside sheet for [target].
void openSetAside(BuildContext context, TargetRef target) =>
    showMelfiSheet<void>(context, setAsidePage(target));

/// Opens the take-back sheet for [target].
void openTakeBack(BuildContext context, TargetRef target) =>
    showMelfiSheet<void>(context, takeBackPage(target));

/// Adds or edits a goal (name, target) or a wish item (name, price, need or
/// want, link, note, "Hedef yap").
class _TargetForm extends ConsumerStatefulWidget {
  const _TargetForm({required this.goal, this.editing});

  final bool goal;
  final TargetRef? editing;

  @override
  ConsumerState<_TargetForm> createState() => _TargetFormState();
}

class _TargetFormState extends ConsumerState<_TargetForm> {
  final _name = TextEditingController();
  final _amount = TextEditingController();
  final _link = TextEditingController();
  final _note = TextEditingController();
  bool _need = true;
  bool _isGoal = false;

  /// The stored amount when editing; a blank field keeps it (amounts may be
  /// hidden, so the field starts empty).
  int? _current;

  /// The goal or item the form opened with.
  DataClass? _opened;
  late final AppPrefs _prefs;
  String? _nameError, _amountError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final prefs = _prefs = ref.read(prefsProvider);
    final data = ref.read(savingsProvider).value;
    switch (widget.editing) {
      case GoalRef(:final id):
        final g = data?.goals.where((g) => g.goal.id == id).firstOrNull?.goal;
        if (g != null) {
          _opened = g;
          _current = g.targetKurus;
          _name.text = g.name;
          _amount.text = amountPrefill(g.targetKurus, prefs);
        }
      case ItemRef(:final id):
        final i = data?.items.where((i) => i.item.id == id).firstOrNull?.item;
        if (i != null) {
          _opened = i;
          _current = i.priceKurus;
          _name.text = i.name;
          _amount.text = amountPrefill(i.priceKurus, prefs);
          _link.text = i.link ?? '';
          _note.text = i.note ?? '';
          _need = i.need;
          _isGoal = i.isGoal;
        }
      case null:
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _amount, _link, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _blank(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _save() async {
    if (_saving) return;
    final l10n = context.l10n;
    final name = _name.text.trim();
    final (amount, ok) = readAmount(
      _amount.text,
      blank: blankMeans(_current, _prefs, null),
    );
    setState(() {
      _nameError = name.isEmpty ? l10n.savingsNameError : null;
      _amountError = !ok || amount == null || amount <= 0
          ? l10n.errorAmountExample('1.250,50')
          : null;
    });
    if (_nameError != null || _amountError != null) {
      Haptics.play(Haptic.error);
      return;
    }
    setState(() => _saving = true);
    final repo = ref.read(savingsRepoProvider);
    final toast = ref.read(toastProvider.notifier);
    final edits = ref.read(userEditsProvider);
    final sheet = SheetController.of(context);
    final draft = WishDraft(
      name: name,
      priceKurus: amount!,
      need: _need,
      link: _blank(_link),
      note: _blank(_note),
      isGoal: _isGoal,
    );
    try {
      switch (widget.editing) {
        case null when widget.goal:
          final id = await repo.addGoal(name: name, targetKurus: amount);
          undoToast(toast, l10n.savingsAdded(name), () => repo.deleteGoal(id));
        case null:
          final id = await repo.addItem(draft);
          undoToast(toast, l10n.savingsAdded(name), () => repo.deleteItem(id));
        case GoalRef(:final id):
          await edits.over([
            ?_opened,
          ], () => repo.updateGoal(id, name: name, targetKurus: amount));
          toast.show(l10n.savingsUpdated(name));
        case ItemRef(:final id):
          await edits.over([?_opened], () => repo.updateItem(id, draft));
          toast.show(l10n.savingsUpdated(name));
      }
      if (mounted) sheet.close();
    } on StateError {
      if (mounted) setState(() => _saving = false);
      toast.show(l10n.savingsGoalOffBlocked, haptic: Haptic.error);
    } catch (_) {
      if (mounted) setState(() => _saving = false);
      failedToast(toast);
    }
  }

  Future<void> _delete(String id) async {
    final repo = ref.read(savingsRepoProvider);
    final toast = ref.read(toastProvider.notifier);
    final edits = ref.read(userEditsProvider);
    final name = _name.text.trim();
    final l10n = context.l10n;
    SheetController.of(context).close();
    try {
      await edits.over([?_opened], () => repo.deleteGoal(id), revive: false);
      undoToast(
        toast,
        l10n.savingsGoalDeleted(name),
        () => repo.restoreGoal(id),
        haptic: Haptic.warning,
      );
    } catch (_) {
      failedToast(toast);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final editing = widget.editing;
    final fields = <Widget>[
      MTextField(
        label: l10n.savingsName,
        controller: _name,
        maxLength: 60,
        errorText: _nameError,
        autofocus: editing == null,
      ),
      MTextField(
        label: widget.goal ? l10n.savingsTarget : l10n.savingsPrice,
        controller: _amount,
        keyboardType: _amountKeyboard,
        errorText: _amountError,
        hint: amountHint(_current, _prefs, null),
      ),
      if (!widget.goal) ...[
        MSegmented<bool>(
          semanticLabel: '${l10n.savingsNeed} / ${l10n.savingsWant}',
          segments: [
            MSegment(true, l10n.savingsNeed),
            MSegment(false, l10n.savingsWant),
          ],
          value: _need,
          onChanged: (v) => setState(() => _need = v),
        ),
        MTextField(
          label: l10n.savingsLink,
          controller: _link,
          keyboardType: TextInputType.url,
          maxLength: 300,
        ),
        MTextField(label: l10n.savingsNote, controller: _note, maxLength: 200),
        MSwitchRow(
          label: l10n.savingsMakeGoal,
          sub: l10n.savingsMakeGoalSub,
          value: _isGoal,
          onChanged: (v) => setState(() => _isGoal = v),
        ),
      ],
      MButton(
        label: editing == null ? l10n.savingsAdd : l10n.actionSave,
        onPressed: _saving ? null : _save,
      ),
      if (editing case GoalRef(:final id))
        MButton(
          label: l10n.savingsDelete,
          kind: MButtonKind.danger,
          onPressed: () => _delete(id),
        ),
    ];
    return SubmitOnEnter(
      onSubmit: _saving ? null : _save,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, f) in fields.indexed) ...[
            if (i > 0) const SizedBox(height: 12),
            f,
          ],
        ],
      ),
    );
  }
}

/// A selectable account row: letter, name, a line under it and an amount.
class _AccountOption extends StatelessWidget {
  const _AccountOption({
    required this.name,
    required this.line,
    required this.trailing,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final String? line;
  final String trailing;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    const radius = BorderRadius.all(Radius.circular(12));
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: Pressable(
        borderRadius: radius,
        haptic: selected ? null : Haptic.select,
        onTap: onTap,
        child: AnimatedContainer(
          duration: context.reduceMotion ? Duration.zero : Motion.segment,
          curve: Motion.curve,
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(
              color: selected ? c.accent : c.line,
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              LetterTile(name),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: walletText(context, 14, weight: FontWeight.w500),
                    ),
                    if (line != null)
                      Text(
                        line!,
                        style: walletText(context, 12, color: c.muted),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(trailing, style: walletText(context, 14)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Sets money aside for a target, or takes it back.
class _MoneyForm extends ConsumerStatefulWidget {
  const _MoneyForm(this.target, {required this.takeBack});

  final TargetRef target;
  final bool takeBack;

  @override
  ConsumerState<_MoneyForm> createState() => _MoneyFormState();
}

class _MoneyFormState extends ConsumerState<_MoneyForm> {
  final _amount = TextEditingController();
  String? _account;
  bool _move = false;
  String? _moveTo;
  String? _amountError;
  bool _saving = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save(int held) async {
    if (_saving) return;
    final l10n = context.l10n;
    final account = _account;
    final (typed, ok) = readAmount(_amount.text);
    final invalid = !ok || typed == null || typed <= 0;
    setState(
      () => _amountError = invalid ? l10n.errorAmountExample('1.250,50') : null,
    );
    if (invalid || account == null) {
      Haptics.play(Haptic.error);
      return;
    }
    final amount = widget.takeBack && typed > held ? held : typed;
    setState(() => _saving = true);
    final repo = ref.read(savingsRepoProvider);
    final toast = ref.read(toastProvider.notifier);
    final prefs = ref.read(prefsProvider);
    final today = ref.read(todayProvider);
    final sheet = SheetController.of(context);
    final money = prefs.money(amount);
    try {
      if (widget.takeBack) {
        final id = await repo.takeBack(
          widget.target,
          accountId: account,
          amountKurus: amount,
          date: today,
        );
        undoToast(
          toast,
          l10n.savingsTakeBackDone(money),
          () => repo.removeRecord(id),
        );
      } else {
        final moveTo = _move ? _moveTo : null;
        final id = await repo.setAside(
          widget.target,
          accountId: account,
          amountKurus: amount,
          date: today,
          moveToAccountId: moveTo,
        );
        undoToast(
          toast,
          moveTo == null
              ? l10n.savingsSetAsideDone(money)
              : l10n.savingsSetAsideMoved(money),
          () => repo.undoSetAside(id),
        );
      }
      if (mounted) sheet.close();
    } catch (_) {
      if (mounted) setState(() => _saving = false);
      failedToast(toast);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final prefs = ref.watch(prefsProvider);
    final data = ref.watch(savingsProvider).value;
    final accounts = ref.watch(walletProvider).value?.accounts ?? const [];
    final rows = data?.setAsides ?? const <SetAside>[];
    final reserved = data?.reservedByAccount ?? const {};
    final t = widget.target;

    // Take-back lists only the accounts holding money for the target.
    final options = widget.takeBack
        ? [
            for (final a in accounts)
              if (heldIn(t, a.account.id, rows) > 0) a,
          ]
        : accounts;
    _account ??= () {
      final most = mostHeldAccount(t, rows);
      if (options.any((a) => a.account.id == most)) return most;
      final wallet = ref.read(walletProvider).value;
      final preferred = wallet?.defaultPayment;
      if (preferred != null &&
          options.any((a) => a.account.id == preferred.id)) {
        return preferred.id;
      }
      return options.firstOrNull?.account.id;
    }();
    final account = _account;
    final held = account == null ? 0 : heldIn(t, account, rows);
    final targets = [
      for (final a in accounts)
        if (a.account.id != account) a,
    ];
    if (_moveTo == null || _moveTo == account) {
      _moveTo = targets.firstOrNull?.account.id;
    }

    String? freeLine(AccountView a) {
      final free = a.balanceKurus - (reserved[a.account.id] ?? 0);
      return free >= 0
          ? l10n.savingsFree(prefs.money(free))
          : l10n.savingsShort(prefs.money(-free));
    }

    final canSave =
        !_saving && account != null && (!widget.takeBack || held > 0);
    final fields = <Widget>[
      FormNote(l10n.savingsFor(_nameOf(data, t))),
      MTextField(
        label: l10n.savingsAmount,
        controller: _amount,
        keyboardType: _amountKeyboard,
        errorText: _amountError,
        autofocus: true,
        hint: widget.takeBack ? amountPrefill(held, prefs) : null,
      ),
      if (widget.takeBack) FormNote(l10n.savingsTakeBackMax(prefs.money(held))),
      Text(
        widget.takeBack ? l10n.savingsFromAccount : l10n.savingsWhichAccount,
        style: walletText(context, 12, color: context.colors.muted),
      ),
      for (final a in options)
        _AccountOption(
          name: a.account.name,
          line: widget.takeBack
              ? l10n.savingsHeldHere(prefs.money(heldIn(t, a.account.id, rows)))
              : freeLine(a),
          trailing: prefs.money(a.balanceKurus),
          selected: a.account.id == account,
          onTap: () => setState(() => _account = a.account.id),
        ),
      if (!widget.takeBack) ...[
        MSwitchRow(
          label: l10n.savingsMoveTo,
          sub: l10n.savingsMoveToSub,
          value: _move,
          onChanged: (v) => setState(() => _move = v && targets.isNotEmpty),
        ),
        AnimatedSize(
          duration: context.reduceMotion ? Duration.zero : Motion.fold,
          curve: Motion.ui,
          alignment: Alignment.topCenter,
          child: !_move
              ? const SizedBox(width: double.infinity)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.savingsMoveTarget,
                      style: walletText(
                        context,
                        12,
                        color: context.colors.muted,
                      ),
                    ),
                    for (final a in targets) ...[
                      const SizedBox(height: 8),
                      _AccountOption(
                        name: a.account.name,
                        line: null,
                        trailing: prefs.money(a.balanceKurus),
                        selected: a.account.id == _moveTo,
                        onTap: () => setState(() => _moveTo = a.account.id),
                      ),
                    ],
                  ],
                ),
        ),
      ] else
        FormNote(l10n.savingsTakeBackNote),
      MButton(
        label: widget.takeBack ? l10n.savingsTakeBack : l10n.savingsSetAside,
        onPressed: canSave ? () => _save(held) : null,
      ),
    ];
    return SubmitOnEnter(
      onSubmit: canSave ? () => _save(held) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, f) in fields.indexed) ...[
            if (i > 0) const SizedBox(height: 10),
            f,
          ],
        ],
      ),
    );
  }
}

/// A goal's or item's detail: price, kind, link, note, progress, history and
/// what can be done with it.
class _TargetDetail extends ConsumerWidget {
  const _TargetDetail(this.target);

  final TargetRef target;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final prefs = ref.watch(prefsProvider);
    final today = ref.watch(todayProvider);
    final c = context.colors;
    final data = ref.watch(savingsProvider).value;
    final accounts = ref.watch(walletProvider).value?.accounts ?? const [];
    final repo = ref.read(savingsRepoProvider);
    final toast = ref.read(toastProvider.notifier);
    if (data == null) return const SizedBox.shrink();

    final goal = switch (target) {
      GoalRef(:final id) =>
        data.goals.where((g) => g.goal.id == id).firstOrNull,
      ItemRef() => null,
    };
    final item = switch (target) {
      ItemRef(:final id) =>
        data.items.where((i) => i.item.id == id).firstOrNull,
      GoalRef() => null,
    };
    if (goal == null && item == null) return const SizedBox.shrink();
    final isGoal = goal != null || item!.item.isGoal;
    final saved = goal?.savedKurus ?? item!.savedKurus;
    final whole = goal?.goal.targetKurus ?? item!.item.priceKurus;
    final name = goal?.goal.name ?? item!.item.name;
    final history = [
      for (final s in data.setAsides)
        if (target.matches(s)) s,
    ];

    // Forms open as pages inside this sheet (one sheet at a time); actions
    // close it first.
    final sheet = SheetController.of(context);
    void closeThen(void Function() next) {
      sheet.close();
      next();
    }

    Future<void> remove(SetAside s) async {
      try {
        await repo.removeRecord(s.id);
        undoToast(
          toast,
          s.transferId != null
              ? l10n.savingsRecordRemovedTransfer
              : l10n.savingsRecordRemoved,
          () => repo.restoreRecord(s.id),
          haptic: Haptic.warning,
        );
      } on StateError {
        toast.show(l10n.savingsRecordBlocked, haptic: Haptic.error);
      } catch (_) {
        failedToast(toast);
      }
    }

    Widget historyRow(SetAside s) {
      final accountName =
          accounts
              .where((a) => a.account.id == s.accountId)
              .firstOrNull
              ?.account
              .name ??
          '';
      final sub = s.amountKurus < 0
          ? l10n.savingsTakenBack
          : s.transferId != null
          ? l10n.savingsByTransfer
          : null;
      return Container(
        constraints: const BoxConstraints(minHeight: 52),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: c.line)),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 52,
              child: Text(
                l10n.relativeDay(s.date, today: today),
                style: walletText(context, 12, color: c.muted),
              ),
            ),
            LetterTile(accountName),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    accountName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: walletText(context, 13, weight: FontWeight.w500),
                  ),
                  if (sub != null)
                    Text(sub, style: walletText(context, 12, color: c.muted)),
                ],
              ),
            ),
            Text(prefs.money(s.amountKurus), style: walletText(context, 13)),
            MIconButton(
              icon: Lu.undo2,
              label: l10n.savingsRemoveRecord,
              bordered: false,
              onPressed: () => remove(s),
            ),
          ],
        ),
      );
    }

    final ayir = MButton(
      label: l10n.savingsSetAside,
      kind: goal != null ? MButtonKind.primary : MButtonKind.soft,
      onPressed: () => sheet.push(setAsidePage(target)),
    );
    final geriAl = MButton(
      label: l10n.savingsTakeBack,
      kind: MButtonKind.soft,
      onPressed: saved > 0 ? () => sheet.push(takeBackPage(target)) : null,
    );

    final parts = <Widget>[
      Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Text(
              prefs.money(whole),
              style: walletText(context, 23, weight: FontWeight.w500),
            ),
          ),
          if (item != null) ...[
            KindDot(need: item.item.need),
            const SizedBox(width: 6),
            Text(
              item.item.need ? l10n.savingsNeed : l10n.savingsWant,
              style: walletText(context, 13, color: c.ink2),
            ),
          ] else
            Text(
              l10n.savingsGoalLabel,
              style: walletText(context, 13, color: c.ink2),
            ),
          MIconButton(
            icon: Lu.pencil,
            label: l10n.savingsEdit,
            bordered: false,
            onPressed: () => sheet.push(editTargetPage(target)),
          ),
        ],
      ),
      if (item?.item.link case final link?)
        Row(
          children: [
            Icon(Lu.externalLink, size: 14, color: c.muted),
            const SizedBox(width: 6),
            Expanded(
              child: SelectableText(
                link,
                style: walletText(context, 13, color: c.accent),
              ),
            ),
          ],
        ),
      if (item?.item.note case final note?)
        Text(note, style: walletText(context, 13, color: c.muted)),
      if (isGoal) ...[
        InnerCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.savingsProgress(prefs.money(saved), prefs.money(whole)),
                style: walletText(context, 15, weight: FontWeight.w500),
              ),
              const SizedBox(height: 8),
              MeterBar(share: (saved / whole).clamp(0.0, 1.0), color: c.accent),
              const SizedBox(height: 8),
              Text(
                saved >= whole
                    ? l10n.savingsDone
                    : l10n.savingsLeft(prefs.money(whole - saved)),
                style: walletText(context, 12, color: c.muted),
              ),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.savingsHistory,
              style: walletText(context, 12, color: c.muted),
            ),
            const SizedBox(height: 4),
            if (history.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  l10n.savingsNoHistory,
                  style: walletText(context, 14, color: c.muted),
                ),
              ),
            for (final s in history) historyRow(s),
          ],
        ),
      ] else
        MSwitchRow(
          label: l10n.savingsMakeGoal,
          sub: l10n.savingsMakeGoalSub,
          value: false,
          onChanged: (_) async {
            final i = item.item;
            try {
              await repo.updateItem(
                i.id,
                WishDraft(
                  name: i.name,
                  priceKurus: i.priceKurus,
                  need: i.need,
                  link: i.link,
                  note: i.note,
                  isGoal: true,
                ),
              );
            } catch (_) {
              failedToast(toast);
            }
          },
        ),
      if (goal != null) ...[
        ayir,
        geriAl,
        MButton(
          label: l10n.savingsUsed,
          kind: MButtonKind.ghost,
          onPressed: () => closeThen(() async {
            try {
              await repo.useGoal(goal.goal.id);
              undoToast(
                toast,
                l10n.savingsUsedToast(name),
                () => repo.undoUse(goal.goal.id),
              );
            } catch (_) {
              failedToast(toast);
            }
          }),
        ),
      ] else ...[
        MButton(
          label: l10n.savingsBuy,
          onPressed: () => sheet.push(buyPage(context, item!.item.id)!),
        ),
        if (isGoal)
          Row(
            children: [
              Expanded(child: ayir),
              const SizedBox(width: 8),
              Expanded(child: geriAl),
            ],
          ),
        MButton(
          label: l10n.savingsDrop,
          kind: MButtonKind.ghost,
          onPressed: () => closeThen(() async {
            try {
              await repo.drop(item!.item.id);
              undoToast(
                toast,
                l10n.savingsDroppedToast(name),
                () => repo.undoDrop(item.item.id),
                haptic: Haptic.warning,
              );
            } catch (_) {
              failedToast(toast);
            }
          }),
        ),
      ],
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, p) in parts.indexed) ...[
          if (i > 0) const SizedBox(height: 12),
          p,
        ],
      ],
    );
  }
}
