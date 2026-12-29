import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/core/database/app_database.dart' as appdb;
import 'package:monatiza/core/sync/hlc.dart';
import 'package:monatiza/core/sync/hlc_clock.dart';
import 'package:monatiza/modules/receipts/data/receipt_duplicate_finder.dart';
import 'package:monatiza/modules/receipts/data/receipt_repository_drift.dart';
import 'package:monatiza/modules/receipts/domain/duplicate_finder.dart';
import 'package:monatiza/modules/receipts/domain/receipt_review.dart';

void main() {
  late appdb.AppDatabase db;
  late ReceiptRepositoryDrift repo;
  late ReceiptDuplicateFinder finder;

  setUp(() {
    db = appdb.AppDatabase(NativeDatabase.memory());
    final clock = HlcClock(Hlc.initial('dev', wallTime: DateTime.utc(2026, 12, 20)));
    repo = ReceiptRepositoryDrift(
        database: db, clock: clock, deviceId: 'dev', userId: 'user-1');
    finder = ReceiptDuplicateFinder(db);
  });
  tearDown(() => db.close());

  ReceiptItemReview item(String description) => ReceiptItemReview(
        description: description,
        quantity: 1,
        unit: 'UN',
        unitPriceCents: 1000,
        totalPriceCents: 1000,
        categoryId: 'cat-x',
        categorySource: CategorySource.user,
      );

  Future<void> seed({
    required String source,
    String? merchant,
    String? cnpj,
    String? accessKey,
    required int total,
    required String issuedAt,
    String description = 'Produto',
  }) =>
      repo.save(ConfirmedReceipt(
        source: source,
        extractionSource: source,
        merchant: merchant,
        cnpj: cnpj,
        accessKey: accessKey,
        issuedAt: issuedAt,
        totalCents: total,
        items: [item(description)],
      ));

  test('finds a stored ticket matching a new keyless candidate', () async {
    await seed(
      source: 'QR',
      merchant: 'Loja X',
      cnpj: '11.222.333/0001-81',
      total: 2599,
      issuedAt: '2026-12-20T10:00:00-03:00',
    );

    final hit = await finder.check(DuplicateCandidate(
      cnpj: '11222333000181',
      name: 'Loja X',
      totalCents: 2599,
      issuedAt: '2026-12-20T10:10:00-03:00',
      isManual: false,
      hasKey: false,
    ));
    expect(hit, isNotNull);
    expect(hit!.name, 'Loja X');

    final miss = await finder.check(DuplicateCandidate(
      cnpj: '11222333000181',
      name: 'Loja X',
      totalCents: 100, // different total
      issuedAt: '2026-12-20T10:10:00-03:00',
      isManual: false,
      hasKey: false,
    ));
    expect(miss, isNull);
  });

  test('uses the item description as the name for a stored manual expense',
      () async {
    await seed(
      source: 'MANUAL',
      total: 1550,
      issuedAt: '2026-12-20T00:00:00.000-03:00',
      description: 'Almoço',
    );

    final hit = await finder.check(DuplicateCandidate(
      name: 'almoco', // normalized match of "Almoço"
      totalCents: 1550,
      issuedAt: '2026-12-20T00:00:00.000-03:00',
      isManual: true,
      hasKey: false,
    ));
    expect(hit, isNotNull);
    expect(hit!.name, 'Almoço');
    expect(hit.showTime, isFalse); // midnight: no real time
  });

  test('does not match a different manual description on the same day', () async {
    await seed(
      source: 'MANUAL',
      total: 1550,
      issuedAt: '2026-12-20T00:00:00.000-03:00',
      description: 'Jantar',
    );

    final miss = await finder.check(DuplicateCandidate(
      name: 'Almoço',
      totalCents: 1550,
      issuedAt: '2026-12-20T00:00:00.000-03:00',
      isManual: true,
      hasKey: false,
    ));
    expect(miss, isNull);
  });
}
