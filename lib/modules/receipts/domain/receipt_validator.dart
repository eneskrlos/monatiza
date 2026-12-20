import 'package:monatiza/core/time/br_date.dart';
import 'package:monatiza/modules/receipts/domain/receipt_review.dart';

/// Pure validation of a reviewed receipt before saving (RF-02.4). The duplicate
/// `access_key` check needs the database, so it lives in the repository.
///
/// An invalid date is a blocking error; a total mismatch and a weighed-line
/// mismatch are warnings the user may confirm past (decision T-10 #2), because
/// SEFAZ/AI data can be imperfect.
class ReceiptValidator {
  const ReceiptValidator({this.weighedToleranceCents = 1});

  /// Allowed difference for a weighed line: ±R$ 0,01 (RF-02.4).
  final int weighedToleranceCents;

  ReceiptValidation validate(ConfirmedReceipt receipt) {
    final sum =
        receipt.items.fold<int>(0, (acc, item) => acc + item.totalPriceCents);

    final weighedMismatches = <int>[];
    for (var i = 0; i < receipt.items.length; i++) {
      final item = receipt.items[i];
      if (!item.isWeighed) continue;
      final expected = (item.quantity * item.unitPriceCents).round();
      if ((expected - item.totalPriceCents).abs() > weighedToleranceCents) {
        weighedMismatches.add(i);
      }
    }

    return ReceiptValidation(
      dateValid: _isValidDate(receipt.issuedAt),
      totalMatches: sum == receipt.totalCents,
      lineSumCents: sum,
      weighedMismatchIndexes: weighedMismatches,
    );
  }

  static bool _isValidDate(String issuedAt) {
    if (issuedAt.trim().isEmpty) return false;
    try {
      BrDate.parseIso(issuedAt);
      return true;
    } on FormatException {
      return false;
    }
  }
}

/// Result of [ReceiptValidator.validate].
class ReceiptValidation {
  const ReceiptValidation({
    required this.dateValid,
    required this.totalMatches,
    required this.lineSumCents,
    required this.weighedMismatchIndexes,
  });

  /// The emission date parses (blocking when false).
  final bool dateValid;

  /// Sum of the line totals equals the receipt total (warning when false).
  final bool totalMatches;

  /// Sum of the line totals, for the warning message.
  final int lineSumCents;

  /// Indexes of weighed lines whose `quantity × unit_price` is off by more than
  /// the tolerance (warning).
  final List<int> weighedMismatchIndexes;

  /// Saving is blocked only by a bad date.
  bool get hasBlockingError => !dateValid;

  /// There is a non-blocking warning to confirm.
  bool get hasWarnings => !totalMatches || weighedMismatchIndexes.isNotEmpty;
}
