import '../../../core/database/app_database.dart';

/// 40 saat/hafta × 52 hafta / 12 ay ≈ 173 saat/ay.
const double _monthlyWorkHours = 173;

/// Bir aboneliğin yıllık maliyeti ve çalışma saati karşılığı.
class SubscriptionCost {
  const SubscriptionCost({
    required this.yearlyKurus,
    required this.workHours,
  });

  final int yearlyKurus;
  final double? workHours;
}

/// Aboneliğin yıllık tutarını ve aktif gelir kurallarına göre saatlik çalışma karşılığını hesaplar.
SubscriptionCost subscriptionCost(
  RecurringRule sub,
  List<RecurringRule> rules,
) {
  final yearlyKurus = sub.amountKurus * 12;

  var incomeSum = 0;
  for (final rule in rules) {
    if (!rule.isActive || rule.deletedAt != null) continue;
    if (rule.kind == 'income' || rule.type == 'income') {
      incomeSum += rule.amountKurus;
    }
  }

  final workHours = incomeSum > 0
      ? yearlyKurus / (incomeSum / _monthlyWorkHours)
      : null;

  return SubscriptionCost(yearlyKurus: yearlyKurus, workHours: workHours);
}
