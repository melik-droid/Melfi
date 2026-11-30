import 'package:material_ui/material_ui.dart';

import '../../design/design.dart';
import '../screen_frame.dart';
import '../settings/appearance_page.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ScreenFrame(
      children: [
        Row(
          children: [
            Image.asset(
              'assets/brand/mark-${dark ? 'dark' : 'light'}.png',
              width: 28,
              height: 28,
              excludeFromSemantics: true,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                'Melfi',
                style: Theme.of(context).textTheme.titleLarge!
                    .copyWith(fontSize: 18, fontWeight: FontWeight.w600),
              ),
            ),
            MIconButton(
              icon: Lu.slidersHorizontal,
              label: 'Ayarlar',
              onPressed: () => showMelfiSheet<void>(context, appearancePage()),
            ),
          ],
        ),
        const EmptyState(message: 'Henüz kayıt yok.'),
      ],
    );
  }
}
