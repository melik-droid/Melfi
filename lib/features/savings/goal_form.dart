import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/database/database_provider.dart';
import '../../core/utils/money.dart';
import '../../design/design.dart';

/// "Hedef ekle": name and target amount.
Future<void> showGoalForm(BuildContext context) {
  final db = ProviderScope.containerOf(context, listen: false).read(databaseProvider);
  return showBerrakModal<void>(
    context,
    title: 'Hedef ekle',
    builder: (_, close) => _GoalFormBody(
      onSave: (name, targetKurus) async {
        await db.createSavingsGoal(name: name, targetAmountKurus: targetKurus);
        close();
      },
    ),
  );
}

class _GoalFormBody extends StatefulWidget {
  const _GoalFormBody({required this.onSave});

  final Future<void> Function(String name, int targetKurus) onSave;

  @override
  State<_GoalFormBody> createState() => _GoalFormBodyState();
}

class _GoalFormBodyState extends State<_GoalFormBody> {
  final _name = TextEditingController();
  final _amount = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
    _amount.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  int? get _target {
    final k = MoneyUtils.parseToKurus(_amount.text);
    return (k != null && k > 0) ? k : null;
  }

  bool get _valid => _name.text.trim().isNotEmpty && _target != null;

  Future<void> _submit() async {
    if (!_valid || _saving) return;
    setState(() => _saving = true);
    try {
      await widget.onSave(_name.text.trim(), _target!);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FormLabel('Hedef'),
        const SizedBox(height: 6),
        TextField(
          key: const Key('goalName'),
          controller: _name,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(hintText: 'Örn. Tatil'),
        ),
        const SizedBox(height: 14),
        const FormLabel('Tutar'),
        const SizedBox(height: 6),
        MoneyField(
          key: const Key('goalAmount'),
          controller: _amount,
          onSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: 24),
        PrimaryButton(
          key: const Key('goalSave'),
          label: 'Kaydet',
          onPressed: _valid && !_saving ? _submit : null,
        ),
      ],
    );
  }
}
