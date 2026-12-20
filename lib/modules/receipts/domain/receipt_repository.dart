import 'package:monatiza/modules/receipts/domain/receipt_review.dart';

/// Persists a confirmed receipt (RF-02). The implementation lives in `data/`
/// (D-25).
abstract interface class ReceiptRepository {
  /// Saves [receipt] (the `receipt` row, its `receipt_item` rows and the
  /// `product_catalog` entries) in a single transaction and returns the new
  /// receipt id.
  ///
  /// Throws [DuplicateReceiptException] when [receipt] carries a non-empty
  /// `access_key` that is already stored (RF-02.4).
  Future<String> save(ConfirmedReceipt receipt);
}
