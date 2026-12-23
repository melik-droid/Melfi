import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../design/design.dart';
import '../../l10n/l10n.dart';

/// Opens the site's page on who can see what, in the language of the app.
Future<void> openPrivacy(BuildContext context) async {
  final l10n = context.l10n;
  final toast = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(toastProvider.notifier);
  final page = l10n.localeName == 'tr' ? 'gizlilik' : 'privacy';
  var opened = false;
  try {
    opened = await launchUrl(
      Uri.https('melfi.melik.dev', page),
      mode: LaunchMode.externalApplication,
    );
  } catch (_) {
    // No browser, or one that refuses: the same to the user.
  }
  if (!opened) toast.show(l10n.privacyOpenFailed, haptic: Haptic.error);
}
