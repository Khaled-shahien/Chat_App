import 'package:flutter/widgets.dart';

import '../core/written_text.dart';
import 'gen/app_localizations.dart';

export 'gen/app_localizations.dart';
export 'texts.dart';

extension L10nContext on BuildContext {
  /// The app's texts in the language on screen; English where no language is set up.
  AppLocalizations get l10n =>
      AppLocalizations.of(this) ?? lookupAppLocalizations(const Locale('en'));
}

/// `@sara`, marked so that the "@" stays on the left in Arabic as well.
String usernameTag(String username) => ltr('@$username');
