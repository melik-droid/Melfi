import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/design/theme.dart';

/// A themed app around [child], with the media settings tests care about.
Widget host(
  Widget child, {
  Brightness brightness = Brightness.light,
  bool reduceMotion = false,
  double textScale = 1,
  List<dynamic> overrides = const [],
}) => ProviderScope(
  overrides: [...overrides.cast()],
  child: MaterialApp(
    theme: buildTheme(brightness),
    builder: (context, app) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        disableAnimations: reduceMotion,
        textScaler: TextScaler.linear(textScale),
      ),
      child: app!,
    ),
    home: Scaffold(body: Center(child: child)),
  ),
);
