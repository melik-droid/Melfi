import 'package:material_ui/material_ui.dart';

import '../../design/design.dart';
import '../screen_frame.dart';

class WalletScreen extends StatelessWidget {
  const WalletScreen({super.key});

  @override
  Widget build(BuildContext context) => const ScreenFrame(
    children: [
      ScreenTitle('Cüzdan'),
      EmptyState(message: 'Henüz kart ya da hesap eklemedin.'),
    ],
  );
}
