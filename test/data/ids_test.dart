import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/data/db/ids.dart';
import 'package:uuid/uuid.dart';

void main() {
  test('a rule date has one id whatever the hour or zone', () {
    final id = ruleRecordId('r1', DateTime(2027, 1, 1));
    expect(
      id,
      const Uuid().v5(Namespace.url.value, 'melfi/rule/r1/2027-01-01'),
    );
    expect(ruleRecordId('r1', DateTime(2027, 1, 1, 23, 59)), id);
    expect(ruleRecordId('r1', DateTime.utc(2027, 1, 1)), id);
    expect(ruleRecordId('r1', DateTime(2027, 1, 2)), isNot(id));
    expect(ruleRecordId('r2', DateTime(2027, 1, 1)), isNot(id));
  });

  test('statement and installment ids differ by each part', () {
    final st = statementId('c1', DateTime(2027, 1, 1));
    expect(
      st,
      const Uuid().v5(Namespace.url.value, 'melfi/statement/c1/2027-01-01'),
    );
    expect(statementId('c1', DateTime(2027, 1, 1, 23, 59)), st);
    expect(statementId('c1', DateTime.utc(2027, 1, 1)), st);
    expect(statementId('c1', DateTime(2027, 1, 2)), isNot(st));
    expect(statementId('c2', DateTime(2027, 1, 1)), isNot(st));

    final inst = installmentId('p1', 1);
    expect(
      inst,
      const Uuid().v5(Namespace.url.value, 'melfi/installment/p1/1'),
    );
    expect(installmentId('p1', 1), inst);
    expect(installmentId('p1', 2), isNot(inst));
    expect(installmentId('p2', 1), isNot(inst));

    expect(
      ruleRecordId('same', DateTime(2027, 1, 1)),
      isNot(statementId('same', DateTime(2027, 1, 1))),
    );
  });
}
