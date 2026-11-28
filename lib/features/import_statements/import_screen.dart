import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../design/tokens.dart';
import '../../core/database/database_provider.dart';
import '../../core/import_engine/statement_importer.dart';
import '../../core/utils/money.dart';
import '../money/logic/category_guess.dart';

class ImportScreen extends ConsumerStatefulWidget {
  const ImportScreen({super.key});

  @override
  ConsumerState<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends ConsumerState<ImportScreen> {
  BankTemplate _template = BankTemplate.isBankasi;
  String? _selectedAccountId;
  List<ParsedStatementRow> _rows = const [];
  String? _loadedFileName;
  bool _loading = false;
  bool _importing = false;

  Future<void> _pickFile() async {
    final accounts = ref.read(accountsStreamProvider).value ?? const [];
    final accountId = _selectedAccountId ?? accounts.firstOrNull?.id;
    if (accountId == null) return;

    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['csv', 'xlsx', 'xls', 'pdf', 'txt'],
    );
    if (file == null) return;

    setState(() => _loading = true);

    try {
      final bytes = await file.readAsBytes();

      final targetAcc = accounts.where((a) => a.id == accountId).firstOrNull;
      final parsed = StatementImporter.parseBytes(
        bytes: bytes,
        fileName: file.name,
        targetAccountId: accountId,
        template: _template,
        isCreditCardAccount: targetAcc?.type == 'credit_card',
      );

      final db = ref.read(databaseProvider);
      final rules = await db.watchMerchantRules().first;
      final checked = <ParsedStatementRow>[];
      for (final r in parsed) {
        final dup = await db.hasImportHash(r.importHash);
        final guessed = guessCategory(
          r.description,
          rules,
          importerSuggestion: r.suggestedCategoryId,
        );
        checked.add(
          r.copyWith(
            isDuplicate: dup,
            suggestedCategoryId: guessed ?? r.suggestedCategoryId,
          ),
        );
      }

      setState(() {
        _rows = checked;
        _loadedFileName = file.name;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Dosya okunamadı: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _importRows() async {
    final accountId = _selectedAccountId;
    if (accountId == null) return;

    final toImport = _rows.where((r) => !r.isDuplicate).toList();
    if (toImport.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Aktarılacak yeni (mükerrer olmayan) satır yok.')),
      );
      return;
    }

    setState(() => _importing = true);
    try {
      final db = ref.read(databaseProvider);
      final rules = await db.watchMerchantRules().first;
      for (final r in toImport) {
        final categoryId = guessCategory(
          r.description,
          rules,
          importerSuggestion: r.suggestedCategoryId,
        );
        await db.recordTransaction(
          accountId: accountId,
          type: r.type,
          amountKurus: r.amountKurus,
          occurredAt: r.date,
          description: r.description,
          categoryId: categoryId ?? r.suggestedCategoryId,
          importHash: r.importHash,
          needsReview: true,
        );
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${toImport.length} işlem başarıyla içe aktarıldı!'),
          ),
        );
        setState(() {
          _rows = const [];
          _loadedFileName = null;
        });
      }
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(accountsStreamProvider).value ?? const [];
    final categories = ref.watch(categoriesStreamProvider).value ?? const [];
    final catMap = {for (final c in categories) c.id: c};

    _selectedAccountId ??= accounts.firstOrNull?.id;
    final newCount = _rows.where((r) => !r.isDuplicate).length;
    final dupCount = _rows.where((r) => r.isDuplicate).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Banka Ekstresi İçe Aktar',
            style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '1. Banka Şablonu & Hedef Hesap Seç',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<BankTemplate>(
                    segments: [
                      for (final t in BankTemplate.values)
                        ButtonSegment(value: t, label: Text(t.label)),
                    ],
                    selected: {_template},
                    onSelectionChanged: (s) =>
                        setState(() => _template = s.first),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _selectedAccountId,
                    decoration: const InputDecoration(
                      labelText: 'Aktarılacak Hesap veya Kredi Kartı',
                    ),
                    items: [
                      for (final a in accounts)
                        DropdownMenuItem(value: a.id, child: Text(a.name)),
                    ],
                    onChanged: (v) => setState(() => _selectedAccountId = v),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: _loading ? null : _pickFile,
                    icon: const Icon(Icons.folder_open),
                    label: Text(
                      _loading
                          ? 'Ayrıştırılıyor...'
                          : 'CSV / Excel (.xlsx) / PDF Dosyası Seç',
                    ),
                  ),
                  if (_loadedFileName != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        'Dosya: $_loadedFileName · $newCount yeni işlem, $dupCount mükerrer (otomatik atlanacak)',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (_rows.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Önizleme (${_rows.length} satır)',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                FilledButton.icon(
                  onPressed: _importing || newCount == 0 ? null : _importRows,
                  icon: const Icon(Icons.download_done),
                  label: Text(
                    _importing
                        ? 'Aktarılıyor...'
                        : '$newCount İşlemi İçeri Al',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < _rows.length; i++)
              Card(
                color: _rows[i].isDuplicate
                    ? Colors.grey.withValues(alpha: 0.12)
                    : null,
                child: ListTile(
                  title: Text(
                    _rows[i].description,
                    style: TextStyle(
                      decoration: _rows[i].isDuplicate
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                  subtitle: Text(
                    '${DateFormat('d MMM yyyy', 'tr_TR').format(_rows[i].date)} · ${catMap[_rows[i].suggestedCategoryId]?.name ?? "Kategori"}${_rows[i].isDuplicate ? " · Mükerrer (zaten var)" : ""}',
                  ),
                  trailing: Text(
                    MoneyUtils.formatKurus(
                      _rows[i].type == 'income'
                          ? _rows[i].amountKurus
                          : -_rows[i].amountKurus,
                      showSign: true,
                    ),
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: _rows[i].type == 'income'
                          ? context.berrak.income
                          : context.berrak.debt,
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
