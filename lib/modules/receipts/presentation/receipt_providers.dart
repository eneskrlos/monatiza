import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:monatiza/core/database/database_providers.dart';
import 'package:monatiza/core/identity/identity_providers.dart';
import 'package:monatiza/core/sync/sync_providers.dart';
import 'package:monatiza/modules/ai/ai.dart'
    show aiCategorizerProvider, aiReceiptReaderProvider;
import 'package:monatiza/modules/receipts/data/category_rule_lookup.dart';
import 'package:monatiza/modules/receipts/data/image_reducer.dart';
import 'package:monatiza/modules/receipts/data/mlkit_receipt_reader.dart';
import 'package:monatiza/modules/receipts/data/photo_receipt_reader.dart';
import 'package:monatiza/modules/receipts/data/product_catalog_lookup.dart';
import 'package:monatiza/modules/receipts/data/receipt_preparer.dart';
import 'package:monatiza/modules/receipts/data/receipt_duplicate_finder.dart';
import 'package:monatiza/modules/receipts/data/receipt_qr_reader.dart';
import 'package:monatiza/modules/receipts/data/receipt_repository_drift.dart';
import 'package:monatiza/modules/receipts/data/sefaz_http_client.dart';
import 'package:monatiza/modules/receipts/domain/receipt_repository.dart';
import 'package:monatiza/modules/receipts/domain/receipt_validator.dart';
import 'package:monatiza/modules/receipts/domain/sefaz_client.dart';

/// HTTP client for the SEFAZ public page (D-23/D-47).
final sefazClientProvider = Provider<SefazClient>((ref) {
  return const SefazHttpClient();
});

/// Reads a receipt draft from an NFC-e QR URL (fetch + parse).
final receiptQrReaderProvider = Provider<ReceiptQrReader>((ref) {
  return ReceiptQrReader(client: ref.watch(sefazClientProvider));
});

/// Reduces a receipt photo before sending it to the AI (RF-04.6).
final imageReducerProvider = Provider<ImageReducer>((ref) {
  return const ImageReducer();
});

/// Reads a receipt from a photo: reduce image + AI extraction (T-09, RF-04).
/// Async because the AI reader now records usage (needs the live HLC clock).
final photoReceiptReaderProvider = FutureProvider<PhotoReceiptReader>((ref) async {
  return PhotoReceiptReader(
    reducer: ref.watch(imageReducerProvider),
    aiReader: await ref.watch(aiReceiptReaderProvider.future),
  );
});

/// Looks up known categories in `product_catalog` (RF-02.5).
final productCatalogLookupProvider = Provider<ProductCatalogLookup>((ref) {
  return ProductCatalogLookup(ref.watch(appDatabaseProvider));
});

/// Reads `category_rule` for the no-AI category fallback (RF-05.6).
final categoryRuleLookupProvider = Provider<CategoryRuleLookup>((ref) {
  return CategoryRuleLookup(ref.watch(appDatabaseProvider));
});

/// Reads a receipt photo on-device with ML Kit (no-AI mode, RF-05.6).
final mlKitReceiptReaderProvider = Provider<MlKitReceiptReader>((ref) {
  return MlKitReceiptReader();
});

/// Builds the review rows resolving each line's proposed category (T-10/T-11).
/// Async because the AI categorizer now records usage (needs the live HLC clock).
final receiptPreparerProvider = FutureProvider<ReceiptPreparer>((ref) async {
  return ReceiptPreparer(
    catalog: ref.watch(productCatalogLookupProvider),
    categoryRules: ref.watch(categoryRuleLookupProvider),
    categorizer: await ref.watch(aiCategorizerProvider.future),
  );
});

/// Pure validation of a reviewed receipt before saving (RF-02.4).
final receiptValidatorProvider = Provider<ReceiptValidator>((ref) {
  return const ReceiptValidator();
});

/// Persists a confirmed receipt (RF-02), wired with the database, the live HLC,
/// the device id and the local user id (D-23/D-25/D-44).
final receiptRepositoryProvider = FutureProvider<ReceiptRepository>((ref) async {
  final db = ref.watch(appDatabaseProvider);
  final clock = await ref.watch(hlcClockProvider.future);
  final deviceId = await ref.watch(deviceIdProvider.future);
  final userId = await ref.watch(currentUserIdProvider.future);
  return ReceiptRepositoryDrift(
    database: db,
    clock: clock,
    deviceId: deviceId,
    userId: userId,
  );
});

/// Finds a possible duplicate of a receipt among the stored ones (T-28). Shared
/// by the review screen and the manual-expense screen.
final receiptDuplicateFinderProvider = Provider<ReceiptDuplicateFinder>((ref) {
  return ReceiptDuplicateFinder(ref.watch(appDatabaseProvider));
});
