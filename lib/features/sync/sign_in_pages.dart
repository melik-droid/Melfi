import 'package:material_ui/material_ui.dart';

import '../../design/design.dart';

/// Where signing in starts.
SheetPage emailPage() => SheetPage(
  titleOf: (l10n) => l10n.syncTitle,
  builder: (_) => const SizedBox.shrink(),
);
