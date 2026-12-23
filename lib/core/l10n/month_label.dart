import 'package:monatiza/core/l10n/gen/app_localizations.dart';

/// Brazilian-Portuguese full month name for [date] (e.g. "dezembro"), taken from
/// the localized `monthName` message (12 names in the ARB, no `intl` locale data
/// to initialize — answer 3, D-71).
String monthName(AppLocalizations l10n, DateTime date) =>
    l10n.monthName(date.month.toString());

/// Written month and year for [date] (e.g. "dezembro de 2026").
String monthYearLabel(AppLocalizations l10n, DateTime date) =>
    l10n.monthYear(monthName(l10n, date), date.year.toString());
