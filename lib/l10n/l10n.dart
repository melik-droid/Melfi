/// Translations. Strings live in `lib/l10n/app_<lang>.arb`; `flutter gen-l10n`
/// turns them into `gen/app_localizations.dart`. Turkish is the template.
library;

import 'package:flutter/widgets.dart';

import 'gen/app_localizations.dart';

export '../core/format/dates.dart' show DateText;
export 'gen/app_localizations.dart';
export 'grammar.dart';

/// The languages the interface comes in.
const supportedLocales = [Locale('en'), Locale('tr')];

/// What [Localizations] gives when no app wraps the widget (a bare widget in a
/// test): the template language.
final _template = lookupAppLocalizations(const Locale('tr'));

extension L10nContext on BuildContext {
  AppLocalizations get l10n =>
      Localizations.of<AppLocalizations>(this, AppLocalizations) ?? _template;
}

/// The strings for [locale], for code that has no [BuildContext].
AppLocalizations l10nFor(Locale locale) => lookupAppLocalizations(locale);
