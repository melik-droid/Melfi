import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/design/design.dart';

import '_host.dart';

void main() {
  testWidgets('card face keeps the 1.586 ratio and shows its fields', (
    t,
  ) async {
    await t.pumpWidget(
      host(
        CardFace(
          width: 350,
          color: const Color(0xFF1B1B22),
          bank: 'İş Bankası',
          name: 'Ana kart',
          last4: '5085',
          debtKurus: 4252528,
          dueDate: DateTime(2026, 12, 20),
        ),
      ),
    );
    final size = t.getSize(find.byType(CardFace));
    expect(size.width / size.height, closeTo(1.586, 0.01));
    expect(find.text('İş Bankası'), findsOneWidget);
    expect(find.text('Ana kart'), findsOneWidget);
    expect(find.text('Borç'), findsOneWidget);
    expect(find.text('•••• 5085'), findsOneWidget);
    expect(find.text('₺42.525'), findsOneWidget);
    expect(find.text('Son ödeme 20 Ara'), findsOneWidget);
  });

  testWidgets('card face does not overflow at picker size', (t) async {
    await t.pumpWidget(
      host(
        CardFace(
          width: 150,
          color: const Color(0xFFC9CCD3),
          bank: 'Garanti BBVA',
          name: 'Bonus Platinum',
          last4: '0000',
          debtKurus: 12345678900,
          dueDate: DateTime(2026, 12, 1),
        ),
      ),
    );
    expect(t.takeException(), isNull);
    final size = t.getSize(find.byType(CardFace));
    expect(size.width, closeTo(150, 0.01));
    expect(size.width / size.height, closeTo(1.586, 0.01));
  });

  testWidgets('card face switches text color by background luminance', (
    t,
  ) async {
    await t.pumpWidget(
      host(
        CardFace(
          width: 350,
          color: const Color(0xFF1B1B22),
          bank: 'İş Bankası',
          name: 'Ana kart',
          last4: '5085',
          debtKurus: 4252528,
          dueDate: DateTime(2026, 12, 20),
        ),
      ),
    );
    expect(t.widget<Text>(find.text('İş Bankası')).style?.color, Colors.white);

    await t.pumpWidget(
      host(
        CardFace(
          width: 350,
          color: const Color(0xFFC9CCD3),
          bank: 'Garanti BBVA',
          name: 'Bonus Platinum',
          last4: '0000',
          debtKurus: 100000,
          dueDate: DateTime(2026, 1, 5),
          footer: 'Kesim 10 Oca',
        ),
      ),
    );
    expect(
      t.widget<Text>(find.text('Garanti BBVA')).style?.color,
      const Color(0xFF0E0E12),
    );
    expect(find.text('Kesim 10 Oca'), findsOneWidget);
    expect(find.text('Son ödeme 5 Oca'), findsNothing);
  });

  testWidgets('card face applies scaled radius, shadow and chip gradient', (
    t,
  ) async {
    await t.pumpWidget(
      host(
        CardFace(
          width: 350,
          color: const Color(0xFF1B1B22),
          bank: 'İş Bankası',
          name: 'Ana kart',
          last4: '5085',
          debtKurus: 4252528,
          dueDate: DateTime(2026, 12, 20),
        ),
      ),
    );

    final boxes = t
        .widgetList<DecoratedBox>(
          find.descendant(
            of: find.byType(CardFace),
            matching: find.byType(DecoratedBox),
          ),
        )
        .toList();

    final cardDecoration = boxes.first.decoration as BoxDecoration;
    expect(cardDecoration.color, const Color(0xFF1B1B22));
    expect(cardDecoration.borderRadius, BorderRadius.circular(18));
    expect(cardDecoration.boxShadow, hasLength(1));
    final shadow = cardDecoration.boxShadow!.single;
    expect(shadow.offset, const Offset(0, 10));
    expect(shadow.blurRadius, 24);
    expect(shadow.spreadRadius, -8);
    expect(shadow.color, const Color.fromRGBO(14, 14, 18, 0.35));

    final chipDecoration = boxes.last.decoration as BoxDecoration;
    final gradient = chipDecoration.gradient! as LinearGradient;
    expect(gradient.colors, const [Color(0xFFE9D9A6), Color(0xFFB99B57)]);
  });
}
