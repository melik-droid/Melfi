import 'dart:convert';
import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

import '../utils/money.dart';

enum BankTemplate {
  isBankasi(
    'İş Bankası',
    'İş Bankası hesap hareketi veya Maximum kart ekstresi',
  ),
  ziraatBankasi('Ziraat Bankası', 'Ziraat vadesiz veya Bankkart ekstresi'),
  generic('Genel CSV / Excel', 'Otomatik başlık algılamalı genel şablon');

  const BankTemplate(this.label, this.description);

  final String label;
  final String description;
}

class ParsedStatementRow {
  const ParsedStatementRow({
    required this.date,
    required this.description,
    required this.amountKurus,
    required this.type,
    required this.suggestedCategoryId,
    required this.importHash,
    this.referenceNo,
    this.isDuplicate = false,
  });

  final DateTime date;
  final String description;

  /// Pozitif büyüklük (kuruş).
  final int amountKurus;

  /// income | expense
  final String type;
  final String suggestedCategoryId;
  final String importHash;
  final String? referenceNo;
  final bool isDuplicate;

  ParsedStatementRow copyWith({
    String? suggestedCategoryId,
    bool? isDuplicate,
    String? type,
  }) {
    return ParsedStatementRow(
      date: date,
      description: description,
      amountKurus: amountKurus,
      type: type ?? this.type,
      suggestedCategoryId: suggestedCategoryId ?? this.suggestedCategoryId,
      importHash: importHash,
      referenceNo: referenceNo,
      isDuplicate: isDuplicate ?? this.isDuplicate,
    );
  }
}

/// İş Bankası, Ziraat Bankası ve genel CSV/Excel/PDF banka ekstreleri için ayrıştırıcı.
class StatementImporter {
  const StatementImporter._();

  static List<ParsedStatementRow> parseBytes({
    required Uint8List bytes,
    required String fileName,
    required String targetAccountId,
    required BankTemplate template,
    bool isCreditCardAccount = false,
  }) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.xlsx') || lower.endsWith('.xls')) {
      return _parseExcel(
        bytes: bytes,
        targetAccountId: targetAccountId,
        template: template,
        isCreditCardAccount: isCreditCardAccount,
      );
    }
    if (lower.endsWith('.pdf')) {
      return _parsePdf(
        bytes: bytes,
        targetAccountId: targetAccountId,
        template: template,
        isCreditCardAccount: isCreditCardAccount,
      );
    }
    // Varsayılan: CSV / TXT
    final text = _decodeText(bytes);
    return parseCsvText(
      text: text,
      targetAccountId: targetAccountId,
      template: template,
      isCreditCardAccount: isCreditCardAccount,
    );
  }

  static String _decodeText(Uint8List bytes) {
    try {
      var decoded = utf8.decode(bytes);
      if (decoded.startsWith('\uFEFF')) {
        decoded = decoded.substring(1);
      }
      return decoded;
    } catch (_) {
      return latin1.decode(bytes);
    }
  }

  static List<ParsedStatementRow> parseCsvText({
    required String text,
    required String targetAccountId,
    required BankTemplate template,
    bool isCreditCardAccount = false,
  }) {
    final lines = const LineSplitter()
        .convert(text)
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    if (lines.isEmpty) return const [];

    // Ayırıcıyı otomatik algıla (TR bankaları genelde ';' kullanır)
    final delimiter = _detectDelimiter(lines);
    final rows = lines.map((line) => _splitCsvLine(line, delimiter)).toList();

    return _parseTabularRows(
      rows: rows,
      targetAccountId: targetAccountId,
      template: template,
      isCreditCardAccount: isCreditCardAccount,
    );
  }

  static List<ParsedStatementRow> _parseExcel({
    required Uint8List bytes,
    required String targetAccountId,
    required BankTemplate template,
    bool isCreditCardAccount = false,
  }) {
    final excel = Excel.decodeBytes(bytes);
    final allRows = <List<String>>[];

    for (final sheetName in excel.tables.keys) {
      final sheet = excel.tables[sheetName];
      if (sheet == null) continue;
      for (final row in sheet.rows) {
        final values = row
            .map((cell) => cell?.value?.toString().trim() ?? '')
            .toList();
        if (values.any((v) => v.isNotEmpty)) {
          allRows.add(values);
        }
      }
      if (allRows.isNotEmpty) break;
    }

    return _parseTabularRows(
      rows: allRows,
      targetAccountId: targetAccountId,
      template: template,
      isCreditCardAccount: isCreditCardAccount,
    );
  }

  static List<ParsedStatementRow> _parsePdf({
    required Uint8List bytes,
    required String targetAccountId,
    required BankTemplate template,
    bool isCreditCardAccount = false,
  }) {
    final document = PdfDocument(inputBytes: bytes);
    final extractor = PdfTextExtractor(document);
    final fullText = extractor.extractText();
    document.dispose();

    return parsePdfExtractedText(
      text: fullText,
      targetAccountId: targetAccountId,
      template: template,
      isCreditCardAccount: isCreditCardAccount,
    );
  }

  /// PDF'den çıkarılmış satırlardan (İş Bankası / Ziraat ekstre satırları) işlemleri ayıklar.
  static List<ParsedStatementRow> parsePdfExtractedText({
    required String text,
    required String targetAccountId,
    required BankTemplate template,
    bool isCreditCardAccount = false,
  }) {
    final lines = const LineSplitter()
        .convert(text)
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    final dateRegex = RegExp(r'^(\d{2}[./-]\d{2}[./-]\d{4})\s+(.+)$');
    final amountRegex = RegExp(
      r'([+-]?\d{1,3}(?:\.\d{3})*,\d{2})\s*(?:TL|TRY)?',
    );

    final results = <ParsedStatementRow>[];
    for (final line in lines) {
      final dateMatch = dateRegex.firstMatch(line);
      if (dateMatch == null) continue;

      final parsedDate = parseDate(dateMatch.group(1)!);
      if (parsedDate == null) continue;

      final rest = dateMatch.group(2)!;
      final amountMatches = amountRegex.allMatches(rest).toList();
      if (amountMatches.isEmpty) continue;

      // Vadesiz ekstrede sondaki bakiye olabilir: birden fazla tutar varsa ilk tutar işlem tutarıdır.
      final chosenMatch = amountMatches.length >= 2
          ? amountMatches[amountMatches.length - 2]
          : amountMatches.last;
      final rawAmount = chosenMatch.group(1)!;
      final signedKurus = MoneyUtils.parseToKurus(rawAmount);
      if (signedKurus == null || signedKurus == 0) continue;

      final desc = rest
          .substring(0, chosenMatch.start)
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      final finalDesc = desc.isEmpty ? '${template.label} İşlemi' : desc;

      final txType = _resolveType(
        signedKurus: signedKurus,
        description: finalDesc,
        isCreditCardAccount: isCreditCardAccount,
      );

      results.add(
        ParsedStatementRow(
          date: parsedDate,
          description: finalDesc,
          amountKurus: signedKurus.abs(),
          type: txType,
          suggestedCategoryId: suggestCategory(finalDesc, txType),
          importHash: MoneyUtils.buildImportHash(
            accountId: targetAccountId,
            date: parsedDate,
            amountKurus: signedKurus.abs(),
            description: finalDesc,
          ),
        ),
      );
    }

    return results;
  }

  static List<ParsedStatementRow> _parseTabularRows({
    required List<List<String>> rows,
    required String targetAccountId,
    required BankTemplate template,
    required bool isCreditCardAccount,
  }) {
    if (rows.isEmpty) return const [];

    int headerRowIndex = -1;
    int dateCol = -1;
    int descCol = -1;
    int amountCol = -1;
    int debitCol = -1;
    int creditCol = -1;
    int refCol = -1;

    // İlk 20 satır içinde başlık satırını bul (İş Bankası ve Ziraat Excel'leri üstte hesap özeti bırakır)
    final scanLimit = rows.length < 20 ? rows.length : 20;
    for (var i = 0; i < scanLimit; i++) {
      final normalized = rows[i].map(_normalizeHeader).toList();
      final dIdx = normalized.indexWhere(
        (h) => h.contains('tarih') || h == 'date' || h.contains('islem tarihi'),
      );
      final aIdx = normalized.indexWhere(
        (h) =>
            h.contains('tutar') ||
            h.contains('amount') ||
            h == 'islem tutari' ||
            h == 'harcama tutari',
      );
      final borcIdx = normalized.indexWhere(
        (h) => h == 'borc' || h.contains('borc tutar'),
      );
      final alacakIdx = normalized.indexWhere(
        (h) => h == 'alacak' || h.contains('alacak tutar'),
      );

      if (dIdx != -1 && (aIdx != -1 || borcIdx != -1 || alacakIdx != -1)) {
        headerRowIndex = i;
        dateCol = dIdx;
        amountCol = aIdx;
        debitCol = borcIdx;
        creditCol = alacakIdx;
        descCol = normalized.indexWhere(
          (h) =>
              h.contains('aciklama') ||
              h.contains('islem') &&
                  !h.contains('tarih') &&
                  !h.contains('tutar') ||
              h.contains('isyeri') ||
              h.contains('description'),
        );
        refCol = normalized.indexWhere(
          (h) =>
              h.contains('dekont') ||
              h.contains('fis') ||
              h.contains('referans'),
        );
        break;
      }
    }

    // Başlık bulunamazsa pozisyonel fallback (0: Tarih, 1: Açıklama, 2: Tutar)
    if (headerRowIndex == -1) {
      dateCol = 0;
      descCol = 1;
      amountCol = 2;
    }

    final parsed = <ParsedStatementRow>[];
    for (var r = headerRowIndex + 1; r < rows.length; r++) {
      final row = rows[r];
      if (dateCol >= row.length) continue;

      final date = parseDate(row[dateCol]);
      if (date == null) continue;

      final desc =
          (descCol >= 0 && descCol < row.length && row[descCol].isNotEmpty)
          ? row[descCol].trim()
          : '${template.label} İşlemi';
      final refNo =
          (refCol >= 0 && refCol < row.length && row[refCol].isNotEmpty)
          ? row[refCol].trim()
          : null;

      int? signedKurus;
      String? explicitType;

      if (amountCol >= 0 &&
          amountCol < row.length &&
          row[amountCol].trim().isNotEmpty) {
        signedKurus = MoneyUtils.parseToKurus(row[amountCol]);
      } else {
        final borc = (debitCol >= 0 && debitCol < row.length)
            ? MoneyUtils.parseToKurus(row[debitCol])
            : null;
        final alacak = (creditCol >= 0 && creditCol < row.length)
            ? MoneyUtils.parseToKurus(row[creditCol])
            : null;
        if (borc != null && borc != 0) {
          signedKurus = -borc.abs();
          explicitType = 'expense';
        } else if (alacak != null && alacak != 0) {
          signedKurus = alacak.abs();
          explicitType = 'income';
        }
      }

      if (signedKurus == null || signedKurus == 0) continue;

      final txType =
          explicitType ??
          _resolveType(
            signedKurus: signedKurus,
            description: desc,
            isCreditCardAccount: isCreditCardAccount,
          );

      parsed.add(
        ParsedStatementRow(
          date: date,
          description: desc,
          amountKurus: signedKurus.abs(),
          type: txType,
          suggestedCategoryId: suggestCategory(desc, txType),
          referenceNo: refNo,
          importHash: MoneyUtils.buildImportHash(
            accountId: targetAccountId,
            date: date,
            amountKurus: signedKurus.abs(),
            description: desc,
            referenceNo: refNo,
          ),
        ),
      );
    }

    return parsed;
  }

  static String _resolveType({
    required int signedKurus,
    required String description,
    required bool isCreditCardAccount,
  }) {
    final lower = description.toLowerCase();
    if (isCreditCardAccount) {
      // Kredi kartı ekstrelerinde harcamalar genelde pozitif, iadeler/ödemeler eksi veya "+" / "İADE" olur.
      if (signedKurus < 0 ||
          lower.contains('iade') ||
          lower.contains('ödeme') ||
          lower.contains('odeme')) {
        return 'income';
      }
      return 'expense';
    }
    return signedKurus >= 0 ? 'income' : 'expense';
  }

  static String suggestCategory(String description, String type) {
    final text = _normalizeHeader(description);
    if (type == 'income') {
      if (text.contains('maas') || text.contains('ucret')) {
        return 'cat_inc_salary';
      }
      if (text.contains('faiz') ||
          text.contains('temettu') ||
          text.contains('fon')) {
        return 'cat_inc_interest';
      }
      return 'cat_inc_freelance';
    }

    if (text.contains('migros') ||
        text.contains('bim') ||
        text.contains('a101') ||
        text.contains('sok') ||
        text.contains('carrefour') ||
        text.contains('market') ||
        text.contains('getir')) {
      return 'cat_exp_market';
    }
    if (text.contains('kira') || text.contains('aidat')) {
      return 'cat_exp_housing';
    }
    if (text.contains('turkcell') ||
        text.contains('vodafone') ||
        text.contains('turk telekom') ||
        text.contains('igdas') ||
        text.contains('iski') ||
        text.contains('bedas') ||
        text.contains('enerjisa') ||
        text.contains('netflix') ||
        text.contains('spotify') ||
        text.contains('youtube') ||
        text.contains('fatura')) {
      return 'cat_exp_bills';
    }
    if (text.contains('starbucks') ||
        text.contains('kahve') ||
        text.contains('restoran') ||
        text.contains('yemeksepeti') ||
        text.contains('cafe') ||
        text.contains('burger')) {
      return 'cat_exp_dining';
    }
    if (text.contains('shell') ||
        text.contains('opet') ||
        text.contains('petrol') ||
        text.contains('bp') ||
        text.contains('uber') ||
        text.contains('marti') ||
        text.contains('istanbulkart') ||
        text.contains('hgs')) {
      return 'cat_exp_transport';
    }
    if (text.contains('trendyol') ||
        text.contains('hepsiburada') ||
        text.contains('amazon') ||
        text.contains('teknosa') ||
        text.contains('mediamarkt')) {
      return 'cat_exp_shopping';
    }
    if (text.contains('eczane') ||
        text.contains('hastane') ||
        text.contains('saglik')) {
      return 'cat_exp_health';
    }
    if (text.contains('faiz') ||
        text.contains('kkdf') ||
        text.contains('bsmv') ||
        text.contains('komisyon') ||
        text.contains('masraf')) {
      return 'cat_exp_interest';
    }
    return 'cat_exp_other';
  }

  static DateTime? parseDate(String raw) {
    final trimmed = raw.trim().split(' ').first;
    // dd.MM.yyyy or dd/MM/yyyy or dd-MM-yyyy
    final trMatch = RegExp(r'^(\d{1,2})[./-](\d{1,2})[./-](\d{2,4})$')
        .firstMatch(trimmed);
    if (trMatch != null) {
      final d = int.parse(trMatch.group(1)!);
      final m = int.parse(trMatch.group(2)!);
      var y = int.parse(trMatch.group(3)!);
      if (y < 100) y += 2000;
      if (m >= 1 && m <= 12 && d >= 1 && d <= 31) {
        return DateTime(y, m, d);
      }
    }
    // yyyy-MM-dd
    final isoMatch = RegExp(r'^(\d{4})[./-](\d{1,2})[./-](\d{1,2})$')
        .firstMatch(trimmed);
    if (isoMatch != null) {
      final y = int.parse(isoMatch.group(1)!);
      final m = int.parse(isoMatch.group(2)!);
      final d = int.parse(isoMatch.group(3)!);
      if (m >= 1 && m <= 12 && d >= 1 && d <= 31) {
        return DateTime(y, m, d);
      }
    }
    return DateTime.tryParse(trimmed);
  }

  static String _detectDelimiter(List<String> lines) {
    final sample = lines.take(10).join('\n');
    final semiCount = ';'.allMatches(sample).length;
    final commaCount = ','.allMatches(sample).length;
    final tabCount = '\t'.allMatches(sample).length;
    if (tabCount > semiCount && tabCount > commaCount) return '\t';
    return semiCount >= commaCount ? ';' : ',';
  }

  static List<String> _splitCsvLine(String line, String delimiter) {
    final result = <String>[];
    final buffer = StringBuffer();
    var inQuotes = false;

    for (var i = 0; i < line.length; i++) {
      final char = line[i];
      if (char == '"') {
        if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
          buffer.write('"');
          i++;
        } else {
          inQuotes = !inQuotes;
        }
      } else if (char == delimiter && !inQuotes) {
        result.add(buffer.toString().trim());
        buffer.clear();
      } else {
        buffer.write(char);
      }
    }
    result.add(buffer.toString().trim());
    return result;
  }

  static String _normalizeHeader(String raw) {
    return raw
        .toLowerCase()
        .replaceAll('ı', 'i')
        .replaceAll('İ', 'i')
        .replaceAll('ş', 's')
        .replaceAll('ğ', 'g')
        .replaceAll('ü', 'u')
        .replaceAll('ö', 'o')
        .replaceAll('ç', 'c')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}
