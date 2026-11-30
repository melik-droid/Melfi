import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/today.dart';
import '../../data/db/database.dart';
import '../../data/repos/recurring_repo.dart';

final rulesProvider = StreamProvider<List<RecurringRule>>(
  (ref) => ref.watch(recurringRepoProvider).watchRules(),
);

/// Records written by each rule.
final writtenProvider = StreamProvider<Map<String, int>>(
  (ref) => ref.watch(recurringRepoProvider).watchWritten(),
);

final pendingProvider = StreamProvider<List<Movement>>(
  (ref) => ref.watch(recurringRepoProvider).watchPending(),
);

/// Writes what is due, at launch and whenever the day changes.
final generationProvider = FutureProvider<int>(
  (ref) => ref.watch(recurringRepoProvider).generate(ref.watch(todayProvider)),
);
