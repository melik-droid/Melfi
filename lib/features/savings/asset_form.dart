import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/database/app_database.dart';
import '../../core/database/database_provider.dart';
import '../../core/utils/money.dart';
import '../../design/design.dart';

const _assetTypes = <(String, String)>[
  ('deposit', 'Mevduat'),
  ('fx', 'Döviz'),
  ('gold', 'Altın'),
  ('fund', 'Fon'),
];

String assetTypeLabel(String type) {
  for (final (id, label) in _assetTypes) {
    if (id == type) return label;
  }
  return type;
}

/// "Varlık ekle": name, type, quantity and unit price in TL.
Future<void> showAssetForm(BuildContext context) {
  final db = ProviderScope.containerOf(context, listen: false).read(databaseProvider);
  return showBerrakModal<void>(
    context,
    title: 'Varlık ekle',
    builder: (_, close) => _AssetFormBody(
      onSave: (name, type, quantity, unitKurus) async {
        await db.createAssetHolding(
          name: name,
          assetType: type,
          currency: 'TRY',
          quantity: quantity,
          unitPriceTryKurus: unitKurus,
        );
        close();
      },
    ),
  );
}

/// "Fiyatı güncelle": manual unit price until live prices arrive (Plan 7).
Future<void> showAssetPriceForm(BuildContext context, AssetHolding asset) {
  final db = ProviderScope.containerOf(context, listen: false).read(databaseProvider);
  return showBerrakModal<void>(
    context,
    title: '${asset.name} · Fiyatı güncelle',
    builder: (_, close) => _PriceBody(
      initialKurus: asset.unitPriceTryKurus,
      onSave: (kurus) async {
        await db.updateAssetUnitPrice(asset.id, kurus);
        close();
      },
    ),
  );
}

String _kurusToInput(int kurus) =>
    MoneyUtils.formatKurus(kurus).replaceAll('₺', '').trim();

class _AssetFormBody extends StatefulWidget {
  const _AssetFormBody({required this.onSave});

  final Future<void> Function(
    String name,
    String type,
    double quantity,
    int unitKurus,
  )
  onSave;

  @override
  State<_AssetFormBody> createState() => _AssetFormBodyState();
}

class _AssetFormBodyState extends State<_AssetFormBody> {
  final _name = TextEditingController();
  final _quantity = TextEditingController(text: '1');
  final _price = TextEditingController();
  String _type = 'deposit';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    for (final c in [_name, _quantity, _price]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _quantity.dispose();
    _price.dispose();
    super.dispose();
  }

  double? get _qty {
    final q = double.tryParse(_quantity.text.trim().replaceAll(',', '.'));
    return (q != null && q > 0) ? q : null;
  }

  int? get _unit {
    final k = MoneyUtils.parseToKurus(_price.text);
    return (k != null && k > 0) ? k : null;
  }

  bool get _valid =>
      _name.text.trim().isNotEmpty && _qty != null && _unit != null;

  Future<void> _submit() async {
    if (!_valid || _saving) return;
    setState(() => _saving = true);
    try {
      await widget.onSave(_name.text.trim(), _type, _qty!, _unit!);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FormLabel('Ad'),
        const SizedBox(height: 6),
        TextField(
          key: const Key('assetName'),
          controller: _name,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'Örn. Gram altın'),
        ),
        const SizedBox(height: 14),
        const FormLabel('Tür'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (id, label) in _assetTypes)
              Pressable(
                onTap: () => setState(() => _type = id),
                semanticLabel: label,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: _type == id ? tokens.accentSoft : tokens.raised,
                    borderRadius: BorderRadius.circular(BerrakRadius.chip),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: _type == id ? tokens.accent : tokens.text,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        const FormLabel('Miktar'),
        const SizedBox(height: 6),
        TextField(
          key: const Key('assetQuantity'),
          controller: _quantity,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
          style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()]),
        ),
        const SizedBox(height: 14),
        const FormLabel('Birim fiyat'),
        const SizedBox(height: 6),
        MoneyField(
          key: const Key('assetPrice'),
          controller: _price,
          onSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: 24),
        PrimaryButton(
          key: const Key('assetSave'),
          label: 'Kaydet',
          onPressed: _valid && !_saving ? _submit : null,
        ),
      ],
    );
  }
}

class _PriceBody extends StatefulWidget {
  const _PriceBody({required this.initialKurus, required this.onSave});

  final int initialKurus;
  final Future<void> Function(int kurus) onSave;

  @override
  State<_PriceBody> createState() => _PriceBodyState();
}

class _PriceBodyState extends State<_PriceBody> {
  late final _price = TextEditingController(
    text: _kurusToInput(widget.initialKurus),
  );
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _price.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _price.dispose();
    super.dispose();
  }

  int? get _unit {
    final k = MoneyUtils.parseToKurus(_price.text);
    return (k != null && k > 0) ? k : null;
  }

  Future<void> _submit() async {
    if (_unit == null || _saving) return;
    setState(() => _saving = true);
    try {
      await widget.onSave(_unit!);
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
        const FormLabel('Birim fiyat'),
        const SizedBox(height: 6),
        MoneyField(
          key: const Key('assetNewPrice'),
          controller: _price,
          autofocus: true,
          onSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: 24),
        PrimaryButton(
          key: const Key('assetPriceSave'),
          label: 'Kaydet',
          onPressed: _unit != null && !_saving ? _submit : null,
        ),
      ],
    );
  }
}
