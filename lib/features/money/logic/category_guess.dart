import '../../../core/database/app_database.dart';
import 'moves.dart';

final _lettersWord = RegExp(r'\p{L}+', unicode: true);

/// Açıklama metnine göre en uzun eşleşen işyeri kuralının kategorisini döndürür.
///
/// Eşleşen kural yoksa [importerSuggestion] döndürülür.
String? guessCategory(
  String description,
  List<MerchantRule> rules, {
  String? importerSuggestion,
}) {
  final foldedDesc = foldTr(description);
  String? bestCategoryId;
  var bestLength = -1;

  for (final rule in rules) {
    if (rule.deletedAt != null) continue;
    final foldedPattern = foldTr(rule.pattern.trim());
    if (foldedPattern.isEmpty) continue;
    if (foldedDesc.contains(foldedPattern) &&
        foldedPattern.length > bestLength) {
      bestLength = foldedPattern.length;
      bestCategoryId = rule.categoryId;
    }
  }

  return bestCategoryId ?? importerSuggestion;
}

/// Açıklamanın yalnızca harflerden oluşan ilk kelimesini kural kalıbı olarak önerir.
///
/// Örn. `'MIGROS SANAL MAGAZA'` -> `'MIGROS'`.
String suggestRulePattern(String description) {
  return _lettersWord.firstMatch(description)?.group(0) ?? '';
}
