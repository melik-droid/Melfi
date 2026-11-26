import 'package:material_ui/material_ui.dart';

import '../../design/design.dart';

class PlanScreen extends StatelessWidget {
  const PlanScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    return Scaffold(
      appBar: AppBar(title: const Text('Plan')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            "Plan sekmesi Plan 5'te geliyor.",
            style: TextStyle(fontSize: 15, color: tokens.muted),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}
