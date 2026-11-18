import 'package:flutter/widgets.dart';

import 'app_localizations.dart';

export 'app_localizations.dart';

extension AppLocalizationsX on BuildContext {
  /// The app's strings for the current locale, falling back to English when
  /// no [AppLocalizations] delegate is in the tree (e.g. a widget pumped in a
  /// bare test `MaterialApp`), so translated widgets never throw.
  AppLocalizations get l10n =>
      Localizations.of<AppLocalizations>(this, AppLocalizations) ??
      lookupAppLocalizations(const Locale('en'));
}
