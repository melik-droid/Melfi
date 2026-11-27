import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/router.dart';
import 'package:melfi/app/theme.dart';

import 'overrides.dart';

Future<void> pumpApp(
  WidgetTester t,
  Size size, {
  ThemeData? theme,
  String initialLocation = '/',
  List<dynamic>? extraOverrides,
  List<dynamic>? scopedOverrides,
  TextScaler? textScaler,
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);

  final router = buildRouter(initialLocation: initialLocation);
  addTearDown(router.dispose);

  final app = MaterialApp.router(
    theme: theme ?? buildLightTheme(),
    routerConfig: router,
    builder: textScaler == null
        ? null
        : (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: textScaler),
            child: child!,
          ),
  );

  await t.pumpWidget(
    ProviderScope(
      overrides: [...emptyDbOverrides, ...?extraOverrides?.cast()],
      child: scopedOverrides == null
          ? app
          : ProviderScope(overrides: scopedOverrides.cast(), child: app),
    ),
  );
  await t.pumpAndSettle();
}
