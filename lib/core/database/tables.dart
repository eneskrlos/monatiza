import 'package:drift/drift.dart';

// Database schema (doc/plan.md section 5). Table, column and enum values are in
// English (D-22). Money is stored in integer cents (never double). IDs are
// UUID strings generated on the device. Dates use ISO 8601 strings.
//
// Enum-valued columns are stored as plain text with these allowed values:
//   user.role             : ADMIN | MEMBER
//   receipt.source        : QR | PHOTO | MANUAL
//   receipt.extraction_source : SEFAZ | AI | APP_OCR | MANUAL
//   receipt_item.unit     : UN | KG | L | OTHER
//   receipt_item.category_source : AI | APP | USER
// Typed enums belong to the domain layer of the modules that use them.

/// The four common columns every synced data table carries (doc/memory.md).
/// `updated_at` is the HLC timestamp (stored as text; format defined in T-03).
mixin SyncedColumns on Table {
  /// UUID primary key, generated on the device.
  TextColumn get id => text()();

  /// Hybrid Logical Clock timestamp of the last change.
  TextColumn get updatedAt => text()();

  /// Device id that made the last change.
  TextColumn get updatedBy => text()();

  /// Logical deletion flag (stored as INTEGER 0/1).
  BoolColumn get deleted => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('User')
class Users extends Table with SyncedColumns {
  @override
  String get tableName => 'user';

  TextColumn get name => text()();

  /// ADMIN | MEMBER.
  TextColumn get role => text()();

  TextColumn get deviceId => text()();
}

@DataClassName('Category')
@TableIndex(name: 'idx_category_parent_id', columns: {#parentId})
class Categories extends Table with SyncedColumns {
  @override
  String get tableName => 'category';

  TextColumn get name => text()();

  /// Parent category id; null for top-level categories.
  TextColumn get parentId => text().nullable()();

  BoolColumn get active => boolean().withDefault(const Constant(true))();
}

@DataClassName('Receipt')
@TableIndex(name: 'idx_receipt_user_id', columns: {#userId})
class Receipts extends Table with SyncedColumns {
  @override
  String get tableName => 'receipt';

  TextColumn get userId => text()();

  /// QR | PHOTO | MANUAL.
  TextColumn get source => text()();

  /// SEFAZ | AI | APP_OCR | MANUAL.
  TextColumn get extractionSource => text()();

  TextColumn get merchant => text().nullable()();

  TextColumn get cnpj => text().nullable()();

  /// NFC-e access key. Unique; null for manual expenses (SQLite allows many
  /// NULLs in a UNIQUE column, so manual receipts never collide).
  TextColumn get accessKey => text().nullable().unique()();

  /// ISO 8601 date-time.
  TextColumn get issuedAt => text()();

  TextColumn get paymentMethod => text().nullable()();

  IntColumn get totalCents => integer()();

  /// Free-text note (RF-06, manual expenses). Added in schema v2.
  TextColumn get note => text().nullable()();
}

@DataClassName('ReceiptItem')
@TableIndex(name: 'idx_receipt_item_receipt_id', columns: {#receiptId})
@TableIndex(name: 'idx_receipt_item_category_id', columns: {#categoryId})
class ReceiptItems extends Table with SyncedColumns {
  @override
  String get tableName => 'receipt_item';

  TextColumn get receiptId => text()();

  /// Product code; null for manual expenses.
  TextColumn get code => text().nullable()();

  /// 1-based position of the line in the original ticket (QR/photo); 1 for a
  /// manual expense; null for rows saved before this column existed (T-25,
  /// D-75). Never renumbered when a line is removed; it pairs lines when the
  /// same note is merged on two phones (T-28).
  IntColumn get lineNumber => integer().nullable()();

  TextColumn get description => text()();

  /// Quantity; real because weighed products are fractional (e.g. 0.996 kg).
  RealColumn get quantity => real()();

  /// UN | KG | L | OTHER.
  TextColumn get unit => text()();

  IntColumn get unitPriceCents => integer()();

  IntColumn get totalPriceCents => integer()();

  /// Chosen category id; null while still uncategorized.
  TextColumn get categoryId => text().nullable()();

  /// Category name suggested by the AI (pt_BR), when any.
  TextColumn get aiSuggestedCategory => text().nullable()();

  /// AI | APP | USER.
  TextColumn get categorySource => text()();
}

@DataClassName('ProductCatalog')
class ProductCatalogs extends Table with SyncedColumns {
  @override
  String get tableName => 'product_catalog';

  TextColumn get cnpj => text()();

  TextColumn get code => text()();

  TextColumn get categoryId => text()();
}

@DataClassName('CategoryRule')
class CategoryRules extends Table with SyncedColumns {
  @override
  String get tableName => 'category_rule';

  TextColumn get keyword => text()();

  TextColumn get categoryId => text()();
}

@DataClassName('AiUsage')
class AiUsages extends Table with SyncedColumns {
  @override
  String get tableName => 'ai_usage';

  /// ISO 8601 date (the day the request was made).
  TextColumn get date => text()();

  TextColumn get deviceId => text()();

  IntColumn get inputTokens => integer()();

  IntColumn get outputTokens => integer()();
}

/// Sync bookkeeping, local to each device: it is NOT a synced data table, so it
/// does not carry the common columns (decision in T-02, point 3).
@DataClassName('SyncPeer')
class SyncPeers extends Table {
  @override
  String get tableName => 'sync_peer';

  TextColumn get deviceId => text()();

  TextColumn get name => text()();

  TextColumn get lastHlcSent => text().nullable()();

  TextColumn get lastHlcReceived => text().nullable()();

  /// ISO 8601 of the last successful handshake + exchange with this peer; null
  /// until the first one. Drives the pairing status shown in Settings (T-26).
  TextColumn get lastSyncAt => text().nullable()();

  @override
  Set<Column> get primaryKey => {deviceId};
}
