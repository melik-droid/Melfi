import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/theme.dart';
import 'package:melfi/design/tokens.dart';

Widget host(
  Widget w, {
  bool reduce = false,
  BerrakColors c = BerrakColors.light,
}) => MaterialApp(
  theme: buildLightTheme().copyWith(extensions: [c]),
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
      child: Scaffold(body: Center(child: w)),
    ),
  ),
);
