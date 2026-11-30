import 'package:material_ui/material_ui.dart';

import '../../design/design.dart';
import '../screen_frame.dart';

class BudgetScreen extends StatelessWidget {
  const BudgetScreen({super.key});

  @override
  Widget build(BuildContext context) => const ScreenFrame(
    children: [
      ScreenTitle('Bütçe'),
      EmptyState(message: 'Henüz bütçe sınırı yok.'),
    ],
  );
}
