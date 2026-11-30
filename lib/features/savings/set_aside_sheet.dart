import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/database/database_provider.dart';
import '../../core/utils/money.dart';
import '../../design/design.dart';
import '../home/home_providers.dart';
import '../plan/plan_providers.dart';

/// Settings key holding this month's savings target set by "Maaşı dağıt".
String savingsTargetKey(DateTime month) =>
    'plan.savingsTarget.${yearMonthOf(month)}';

/// "Ayırdım": records money set aside for [goalId], then offers Geri al.
Future<void> showSetAsideSheet(
  BuildContext context, {
  required String goalId,
  required String goalName,
}) {
  final container = ProviderScope.containerOf(context, listen: false);
  final db = container.read(databaseProvider);
  final messengerContext = context;

  return showBerrakModal<void>(
    context,
    title: '$goalName · Ayırdım',
    builder: (modalContext, close) => _SetAsideBody(
      onSave: (amountKurus) async {
        final moveId = await db.setAside(
          goalId: goalId,
          amountKurus: amountKurus,
        );
        close();
        if (!messengerContext.mounted) return;
        showUndoToast(
          messengerContext,
          message: 'Ayrıldı',
          onUndo: () => db.undoSetAside(moveId),
        );
      },
    ),
  );
}

class _SetAsideBody extends ConsumerStatefulWidget {
  const _SetAsideBody({required this.onSave});

  final Future<void> Function(int amountKurus) onSave;

  @override
  ConsumerState<_SetAsideBody> createState() => _SetAsideBodyState();
}

class _SetAsideBodyState extends ConsumerState<_SetAsideBody> {
  final _controller = TextEditingController();
  bool _prefilled = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int? get _amount {
    final k = MoneyUtils.parseToKurus(_controller.text);
    return (k != null && k > 0) ? k : null;
  }

  Future<void> _submit() async {
    final amount = _amount;
    if (amount == null || _saving) return;
    setState(() => _saving = true);
    try {
      await widget.onSave(amount);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    final target = ref.watch(settingProvider(savingsTargetKey(today))).value;
    // Prefill once with this month's target from "Maaşı dağıt", if any.
    if (!_prefilled && target != null) {
      final kurus = int.tryParse(target);
      if (kurus != null && kurus > 0 && _controller.text.isEmpty) {
        _controller.text = MoneyUtils.formatKurus(
          kurus,
        ).replaceAll('₺', '').trim();
      }
      _prefilled = true;
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FormLabel('Tutar'),
        const SizedBox(height: 6),
        MoneyField(
          key: const Key('setAsideAmount'),
          controller: _controller,
          autofocus: true,
          onSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: 24),
        PrimaryButton(
          key: const Key('setAsideSave'),
          label: 'Ayırdım',
          onPressed: (_amount != null && !_saving) ? _submit : null,
        ),
      ],
    );
  }
}
