import 'package:material_ui/material_ui.dart';

import '../../design/design.dart';
import '../screen_frame.dart';

class MovesScreen extends StatelessWidget {
  const MovesScreen({super.key});

  @override
  Widget build(BuildContext context) => const ScreenFrame(
    children: [
      ScreenTitle('Hareketler'),
      EmptyState(message: 'Henüz hareket yok.'),
    ],
  );
}
