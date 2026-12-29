import 'package:drift/drift.dart';

import 'package:monatiza/core/database/app_database.dart' as data;
import 'package:monatiza/core/sync/hlc_clock.dart';
import 'package:monatiza/core/sync/uuid.dart';
import 'package:monatiza/core/time/br_date.dart';
import 'package:monatiza/modules/categories/categories.dart' show reservedCategoryId;
import 'package:monatiza/modules/manual_expenses/domain/manual_expense_draft.dart';
import 'package:monatiza/modules/manual_expenses/domain/manual_expense_exceptions.dart';
import 'package:monatiza/modules/manual_expenses/domain/manual_expense_repository.dart';

/// Drift-backed [ManualExpenseRepository] (D-25). Writes a `receipt`
/// (`source = MANUAL`) and one `receipt_item` in a single transaction, stamping
/// `updated_at` (from the [HlcClock]) and `updated_by` (the device id).
class ManualExpenseRepositoryDrift implements ManualExpenseRepository {
  ManualExpenseRepositoryDrift({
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
  Future<String> add(ManualExpenseDraft draft) async {
    final description = draft.description.trim();
    if (description.isEmpty) {
      throw const EmptyDescriptionException();
    }
    if (draft.amountCents <= 0) {
      throw const InvalidAmountException();
    }
    if (!await _isSelectableCategory(draft.categoryId)) {
      throw const InvalidCategoryException();
    }

    final receiptId = generateUuid();
    final itemId = generateUuid();
    final stamp = _hlcClock.issue();
    final issuedAt = BrDate.isoLocalMidnight(draft.date);
    final paymentMethod = _nullIfBlank(draft.paymentMethod);
    final note = _nullIfBlank(draft.note);

    await _db.transaction(() async {
      await _db.into(_db.receipts).insert(
            data.ReceiptsCompanion.insert(
              id: receiptId,
              updatedAt: stamp,
              updatedBy: _device,
              userId: _user,
              source: 'MANUAL',
              extractionSource: 'MANUAL',
              issuedAt: issuedAt,
              totalCents: draft.amountCents,
              paymentMethod: Value(paymentMethod),
              note: Value(note),
            ),
          );
      await _db.into(_db.receiptItems).insert(
            data.ReceiptItemsCompanion.insert(
              id: itemId,
              updatedAt: stamp,
              updatedBy: _device,
              receiptId: receiptId,
              lineNumber: const Value(1),
              description: description,
              quantity: 1,
              unit: 'UN',
              unitPriceCents: draft.amountCents,
              totalPriceCents: draft.amountCents,
              categoryId: Value(draft.categoryId),
              categorySource: 'USER',
            ),
          );
    });

    return receiptId;
  }

  /// A category is selectable when it exists, is active, not deleted, and is not
  /// the reserved `Sem categoria` (D-46).
  Future<bool> _isSelectableCategory(String id) async {
    if (id == reservedCategoryId) return false;
    final row = await (_db.select(_db.categories)
          ..where((t) =>
              t.id.equals(id) &
              t.active.equals(true) &
              t.deleted.equals(false)))
        .getSingleOrNull();
    return row != null;
  }

  static String? _nullIfBlank(String? value) {
    final trimmed = value?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }
}
