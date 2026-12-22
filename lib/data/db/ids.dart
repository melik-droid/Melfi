import 'package:uuid/uuid.dart';

import 'converters.dart';

const _uuid = Uuid();
const _date = DateOnlyConverter();

/// Derived id for a rule's record on [date], so every device writes the same
/// row for the same date.
String ruleRecordId(String ruleId, DateTime date) =>
    _uuid.v5(Namespace.url.value, 'melfi/rule/$ruleId/${_date.toSql(date)}');

/// Derived id for a card statement closing on [cut], so every device writes
/// the same row for the same cycle.
String statementId(String cardId, DateTime cut) => _uuid.v5(
  Namespace.url.value,
  'melfi/statement/$cardId/${_date.toSql(cut)}',
);

/// Derived id for installment [no] of an installment purchase, so edits keep
/// stable row ids across devices.
String installmentId(String purchaseId, int no) =>
    _uuid.v5(Namespace.url.value, 'melfi/installment/$purchaseId/$no');
