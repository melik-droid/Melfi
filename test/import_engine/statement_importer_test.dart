import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/core/import_engine/statement_importer.dart';

void main() {
  group('StatementImporter (İş Bankası & Ziraat)', () {
    test('parses İş Bankası semicolon CSV with header offset and suggests categories', () {
      const sampleIsBankCsv = '''
Hesap Özeti;İş Bankası Vadesiz
Tarih;Açıklama;İşlem Tutarı;Bakiye
15.11.2026;MAAŞ ÖDEMESİ;65.000,00;65.000,00
16.11.2026;MIGROS TICARET A.S.;-1.245,50;63.754,50
18.11.2026;TURKCELL FATURA;-420,00;63.334,50
''';

      final rows = StatementImporter.parseCsvText(
        text: sampleIsBankCsv,
        targetAccountId: 'acc_isbank_checking',
        template: BankTemplate.isBankasi,
      );

      expect(rows.length, 3);
      expect(rows[0].type, 'income');
      expect(rows[0].amountKurus, 6500000);
      expect(rows[0].suggestedCategoryId, 'cat_inc_salary');

      expect(rows[1].type, 'expense');
      expect(rows[1].amountKurus, 124550);
      expect(rows[1].suggestedCategoryId, 'cat_exp_market');

      expect(rows[2].type, 'expense');
      expect(rows[2].amountKurus, 42000);
      expect(rows[2].suggestedCategoryId, 'cat_exp_bills');
    });

    test('parses Ziraat Bankası separate Borç / Alacak columns', () {
      const sampleZiraatCsv = '''
Tarih;Açıklama;Dekont No;Borç;Alacak
20.11.2026;SHELL AKARYAKIT;ZR-1001;1.850,00;
21.11.2026;HAVALE GELEN;ZR-1002;;5.000,00
''';

      final rows = StatementImporter.parseCsvText(
        text: sampleZiraatCsv,
        targetAccountId: 'acc_ziraat_checking',
        template: BankTemplate.ziraatBankasi,
      );

      expect(rows.length, 2);
      expect(rows[0].type, 'expense');
      expect(rows[0].amountKurus, 185000);
      expect(rows[0].suggestedCategoryId, 'cat_exp_transport');
      expect(rows[0].referenceNo, 'ZR-1001');

      expect(rows[1].type, 'income');
      expect(rows[1].amountKurus, 500000);
    });

    test('parses PDF extracted lines from credit card statement', () {
      const pdfText = '''
İŞ BANKASI MAXIMUM KART EKSTRESİ
10.11.2026 STARBUCKS COFFEE 285,00 TL
12.11.2026 TRENDYOL.COM 3.499,90 TL
14.11.2026 ÖDEME TEŞEKKÜRLER -10.000,00 TL
''';

      final rows = StatementImporter.parsePdfExtractedText(
        text: pdfText,
        targetAccountId: 'card_isbank',
        template: BankTemplate.isBankasi,
        isCreditCardAccount: true,
      );

      expect(rows.length, 3);
      expect(rows[0].type, 'expense');
      expect(rows[0].amountKurus, 28500);
      expect(rows[0].suggestedCategoryId, 'cat_exp_dining');

      expect(rows[1].type, 'expense');
      expect(rows[1].amountKurus, 349990);
      expect(rows[1].suggestedCategoryId, 'cat_exp_shopping');

      expect(rows[2].type, 'income');
      expect(rows[2].amountKurus, 1000000);
    });
  });
}
