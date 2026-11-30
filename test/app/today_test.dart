import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/today.dart';
import 'package:melfi/data/db/providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test("today is the clock's day", () {
    final container = ProviderContainer(
      overrides: [
        clockProvider.overrideWithValue(
          () => DateTime(2026, 11, 30, 23, 59, 59),
        ),
      ],
    );
    addTearDown(container.dispose);
    expect(container.read(todayProvider), DateTime(2026, 11, 30));
  });

  Widget app(DateTime Function() clock) => ProviderScope(
    overrides: [clockProvider.overrideWithValue(clock)],
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: Consumer(
        builder: (context, ref, _) => Text('${ref.watch(todayProvider).day}'),
      ),
    ),
  );

  testWidgets('today moves on at midnight', (t) async {
    var now = DateTime(2026, 11, 30, 23);
    await t.pumpWidget(app(() => now));
    expect(find.text('30'), findsOneWidget);
    now = DateTime(2026, 12, 1, 0, 0, 2);
    await t.pump(const Duration(hours: 1, seconds: 2));
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets('the timer re-arms for the next midnight', (t) async {
    var now = DateTime(2026, 11, 30, 23);
    await t.pumpWidget(app(() => now));
    now = DateTime(2026, 12, 1, 0, 0, 2);
    await t.pump(const Duration(hours: 1, seconds: 2));
    expect(find.text('1'), findsOneWidget);
    now = DateTime(2026, 12, 2, 0, 0, 2);
    await t.pump(const Duration(days: 1));
    expect(find.text('2'), findsOneWidget);
  });

  testWidgets('today refreshes when the app resumes', (t) async {
    var now = DateTime(2026, 11, 30, 10);
    await t.pumpWidget(app(() => now));
    expect(find.text('30'), findsOneWidget);
    now = DateTime(2026, 12, 2, 10);
    // The listener asserts the real transitions, one step at a time.
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      t.binding.handleAppLifecycleStateChanged(state);
    }
    await t.pump();
    expect(find.text('2'), findsOneWidget);
  });

  testWidgets('no timer outlives the scope', (t) async {
    await t.pumpWidget(app(() => DateTime(2026, 11, 30, 10)));
    await t.pumpWidget(const SizedBox());
  });
}
