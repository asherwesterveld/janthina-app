import 'package:flutter/widgets.dart';

import 'app_localizations.dart';
import 'app_localizations_en.dart';

export 'app_localizations.dart';
export 'app_localizations_en.dart';

final AppLocalizations _fallbackLocalizations = AppLocalizationsEn();

AppLocalizations l10nOf(BuildContext context) =>
    Localizations.of<AppLocalizations>(context, AppLocalizations) ??
    _fallbackLocalizations;

extension AppLocalizationsX on BuildContext {
  AppLocalizations get l10n => l10nOf(this);
}
