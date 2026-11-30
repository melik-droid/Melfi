import 'package:material_ui/material_ui.dart';

import '../../design/design.dart';
import '../ledger/entry_sheet.dart';
import '../screen_frame.dart';

class MovesScreen extends StatelessWidget {
  const MovesScreen({super.key});

  @override
  Widget build(BuildContext context) => ScreenFrame(
    children: [
      Row(
        children: [
          const Expanded(child: ScreenTitle('Hareketler')),
          const SizedBox(width: 8),
          MIconButton(
            icon: Lu.plus,
            label: 'Hareket ekle',
            onPressed: () => openEntry(context),
          ),
        ],
      ),
      const EmptyState(message: 'Henüz hareket yok.'),
    ],
  );
}
