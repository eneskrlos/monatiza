import 'package:monatiza/modules/manual_expenses/domain/manual_expense_draft.dart';

/// Saves manual expenses (RF-06). The interface lives in `domain/` and the
/// drift implementation in `data/` (D-25).
abstract interface class ManualExpenseRepository {
  /// Validates [draft] and saves it as a `receipt` with `source = MANUAL` plus
  /// a single `receipt_item`, in one transaction. Returns the new receipt id.
  /// Throws a [ManualExpenseException] subclass on invalid input.
  Future<String> add(ManualExpenseDraft draft);
}
