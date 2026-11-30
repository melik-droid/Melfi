import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/app/app.dart';

void main() {
  testWidgets('app starts', (t) async {
    await t.pumpWidget(const ProviderScope(child: MelfiApp()));
    expect(find.text('Melfi'), findsOneWidget);
  });
}
