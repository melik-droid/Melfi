import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repos/moves_repo.dart';
import '../../design/design.dart';
import '../wallet/wallet_ui.dart';
import 'ledger_model.dart';

/// Removes the record [view] shows, a whole purchase for an installment, and
/// offers undo. False if it could not be removed.
Future<bool> deleteMovement(WidgetRef ref, MoveView view) async {
  final repo = ref.read(movesRepoProvider);
  final toast = ref.read(toastProvider.notifier);
  final m = view.move;
  final entry = m.purchaseId != null
      ? PurchaseRef(m.purchaseId!)
      : MoveRef(m.id);
  try {
    await repo.remove(entry);
    undoToast(
      toast,
      '${view.title} silindi',
      () => repo.restore(entry),
      haptic: Haptic.warning,
    );
    return true;
  } catch (_) {
    failedToast(toast);
    return false;
  }
}
