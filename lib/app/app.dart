import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class MelfiApp extends ConsumerWidget {
  const MelfiApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return const MaterialApp(
      title: 'Melfi',
      debugShowCheckedModeBanner: false,
      home: Scaffold(body: Center(child: Text('Melfi'))),
    );
  }
}
