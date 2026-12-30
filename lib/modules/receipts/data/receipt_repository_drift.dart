import 'package:drift/drift.dart';

import 'package:monatiza/core/database/app_database.dart' as data;
import 'package:monatiza/core/sync/hlc_clock.dart';
import 'package:monatiza/core/sync/uuid.dart';
import 'package:monatiza/modules/categories/categories.dart' show reservedCategoryId;
import 'package:monatiza/modules/receipts/domain/access_key.dart';
import 'package:monatiza/modules/receipts/domain/receipt_exceptions.dart';
import 'package:monatiza/modules/receipts/domain/receipt_repository.dart';
import 'package:monatiza/modules/receipts/domain/receipt_review.dart';

/// Drift-backed [ReceiptRepository] (D-25). Saves the `receipt`, its
/// `receipt_item` rows and the `product_catalog` entries in one transaction,
/// stamping `updated_at` (from the [HlcClock]) and `updated_by` (the device
/// id). Refuses a duplicate non-empty `access_key` (RF-02.4).
class ReceiptRepositoryDrift implements ReceiptRepository {
  ReceiptRepositoryDrift({
    required data.AppDatabase database,
    required HlcClock clock,
    required String deviceId,
    required String userId,
  })  : _db = database,
        _hlcClock = clock,
        _device = deviceId,
        _user = userId;

  final data.AppDatabase _db;
  final HlcClock _hlcClock;
  final String _device;
  final String _user;

  @override
  Future<String> save(ConfirmedReceipt receipt) async {
    // Normalize on the way in (strip separators, upper-case, keep letters) so
    // every stored key has the same shape regardless of the source — QR, AI or
    // a manual correction (T-28). Idempotent.
    final accessKey = AccessKey.normalize(receipt.accessKey);
    if (accessKey != null && await _accessKeyExists(accessKey)) {
      throw DuplicateReceiptException(accessKey);
    }

    final receiptId = generateUuid();

    await _db.transaction(() async {
      final stamp = _hlcClock.issue();
      await _db.into(_db.receipts).insert(
            data.ReceiptsCompanion.insert(
              id: receiptId,
              updatedAt: stamp,
              updatedBy: _device,
              userId: _user,
              source: receipt.source,
              extractionSource: receipt.extractionSource,
              merchant: Value(_nullIfBlank(receipt.merchant)),
              cnpj: Value(_nullIfBlank(receipt.cnpj)),
              accessKey: Value(accessKey),
              issuedAt: receipt.issuedAt,
              paymentMethod: Value(_nullIfBlank(receipt.paymentMethod)),
              totalCents: receipt.totalCents,
            ),
          );

      for (final item in receipt.items) {
        await _db.into(_db.receiptItems).insert(
              data.ReceiptItemsCompanion.insert(
                id: generateUuid(),
                updatedAt: _hlcClock.issue(),
                updatedBy: _device,
                receiptId: receiptId,
                code: Value(_nullIfBlank(item.code)),
                lineNumber: Value(item.lineNumber),
                description: item.description,
                quantity: item.quantity,
                unit: item.unit,
                unitPriceCents: item.unitPriceCents,
                totalPriceCents: item.totalPriceCents,
                categoryId: Value(item.categoryId),
                aiSuggestedCategory:
                    Value(_nullIfBlank(item.aiSuggestedCategory)),
                categorySource: item.categorySource.value,
              ),
            );

        await _upsertCatalog(
          cnpj: _nullIfBlank(receipt.cnpj),
          code: _nullIfBlank(item.code),
          categoryId: item.categoryId,
        );
      }
    });

    return receiptId;
  }

  @override
  Future<bool> accessKeyExists(String accessKey) async {
    final normalized = AccessKey.normalize(accessKey);
    if (normalized == null) return false;
    return _accessKeyExists(normalized);
  }

  Future<bool> _accessKeyExists(String accessKey) async {
    final row = await (_db.select(_db.receipts)
          ..where((t) =>
              t.accessKey.equals(accessKey) & t.deleted.equals(false)))
        .getSingleOrNull();
    return row != null;
  }

  /// Records `code + cnpj -> category_id` in `product_catalog` (RF-02.5). Skips
  /// lines without a code/cnpj and uncategorized lines (the reserved category).
  Future<void> _upsertCatalog({
    required String? cnpj,
    required String? code,
    required String categoryId,
  }) async {
    if (cnpj == null || code == null || categoryId == reservedCategoryId) {
      return;
    }

    final existing = await (_db.select(_db.productCatalogs)
          ..where((t) =>
              t.cnpj.equals(cnpj) &
              t.code.equals(code) &
              t.deleted.equals(false)))
        .getSingleOrNull();

    if (existing == null) {
      await _db.into(_db.productCatalogs).insert(
            data.ProductCatalogsCompanion.insert(
              id: generateUuid(),
              updatedAt: _hlcClock.issue(),
              updatedBy: _device,
              cnpj: cnpj,
              code: code,
              categoryId: categoryId,
            ),
          );
    } else if (existing.categoryId != categoryId) {
      await (_db.update(_db.productCatalogs)
            ..where((t) => t.id.equals(existing.id)))
          .write(
        data.ProductCatalogsCompanion(
          categoryId: Value(categoryId),
          updatedAt: Value(_hlcClock.issue()),
          updatedBy: Value(_device),
        ),
      );
    }
  }

  static String? _nullIfBlank(String? value) {
    final trimmed = value?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }
}
