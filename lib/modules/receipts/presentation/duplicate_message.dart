import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/core/money/money.dart';
import 'package:monatiza/core/time/br_date.dart';
import 'package:monatiza/modules/receipts/domain/duplicate_finder.dart';

/// Builds the pt_BR body of the possible-duplicate warning (T-28): total +
/// date, with the time and comercio only when present, plus "e mais {n}" when
/// there is more than one match, and the closing question. The time is never
/// shown as 00:00 (that means "no real time").
String possibleDuplicateMessage(AppLocalizations l10n, PossibleDuplicate dup) {
  final total = Money.formatBrl(dup.totalCents);
  final date = BrDate.formatIsoDate(dup.issuedAt);
  final name = dup.name;
  final hasName = name != null && name.trim().isNotEmpty;
  final time = dup.showTime ? _hhmm(dup.issuedAt) : null;

  final String fact;
  if (time != null && hasName) {
    fact = l10n.dupFactTimeMerchant(total, date, time, name.trim());
  } else if (time != null) {
    fact = l10n.dupFactTime(total, date, time);
  } else if (hasName) {
    fact = l10n.dupFactMerchant(total, date, name.trim());
  } else {
    fact = l10n.dupFact(total, date);
  }

  final buffer = StringBuffer(fact);
  if (dup.moreCount > 0) {
    buffer.write(' ');
    buffer.write(l10n.dupMore(dup.moreCount));
  }
  buffer.write(' ');
  buffer.write(l10n.dupQuestion);
  return buffer.toString();
}

/// HH:MM of the receipt's own (local) wall clock, as written — not converted to
/// the device time zone — matching the time printed on the ticket.
String _hhmm(String iso) {
  final m = RegExp(r'T(\d{2}):(\d{2})').firstMatch(iso);
  return m == null ? '' : '${m.group(1)}:${m.group(2)}';
}
