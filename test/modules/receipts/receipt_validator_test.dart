import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/modules/receipts/domain/receipt_review.dart';
import 'package:monatiza/modules/receipts/domain/receipt_validator.dart';

ReceiptItemReview _item({
  required int totalPriceCents,
  String unit = 'UN',
  double quantity = 1,
  int unitPriceCents = 0,
}) =>
    ReceiptItemReview(
      description: 'X',
      quantity: quantity,
      unit: unit,
      unitPriceCents: unitPriceCents,
      totalPriceCents: totalPriceCents,
      categoryId: 'cat',
      categorySource: CategorySource.user,
    );

ConfirmedReceipt _receipt({
  required int totalCents,
  required List<ReceiptItemReview> items,
  String issuedAt = '2026-12-11T09:17:46-03:00',
}) =>
    ConfirmedReceipt(
      source: 'QR',
      extractionSource: 'SEFAZ',
      issuedAt: issuedAt,
      totalCents: totalCents,
      items: items,
    );

void main() {
  const validator = ReceiptValidator();

  test('valid receipt: totals add up, date valid, no warnings', () {
    final v = validator.validate(_receipt(
      totalCents: 300,
      items: [_item(totalPriceCents: 100), _item(totalPriceCents: 200)],
    ));
    expect(v.dateValid, isTrue);
    expect(v.totalMatches, isTrue);
    expect(v.hasBlockingError, isFalse);
    expect(v.hasWarnings, isFalse);
  });

  test('discount line (negative) counts toward the sum', () {
    final v = validator.validate(_receipt(
      totalCents: 150,
      items: [_item(totalPriceCents: 200), _item(totalPriceCents: -50)],
    ));
    expect(v.totalMatches, isTrue);
  });

  test('total mismatch is a warning, not blocking', () {
    final v = validator.validate(_receipt(
      totalCents: 999,
      items: [_item(totalPriceCents: 100)],
    ));
    expect(v.totalMatches, isFalse);
    expect(v.lineSumCents, 100);
    expect(v.hasWarnings, isTrue);
    expect(v.hasBlockingError, isFalse);
  });

  test('weighed line within ±1 cent passes', () {
    // 0.996 kg * 1999 c = 1991.004 -> round 1991; line 1991 -> ok.
    final v = validator.validate(_receipt(
      totalCents: 1991,
      items: [
        _item(
          unit: 'KG',
          quantity: 0.996,
          unitPriceCents: 1999,
          totalPriceCents: 1991,
        ),
      ],
    ));
    expect(v.weighedMismatchIndexes, isEmpty);
    expect(v.hasWarnings, isFalse);
  });

  test('weighed line off by more than tolerance is a warning', () {
    final v = validator.validate(_receipt(
      totalCents: 1000,
      items: [
        _item(
          unit: 'KG',
          quantity: 1,
          unitPriceCents: 1000,
          totalPriceCents: 1000 + 5, // 5 cents off, but also breaks total
        ),
      ],
    ));
    expect(v.weighedMismatchIndexes, [0]);
    expect(v.hasWarnings, isTrue);
  });

  test('invalid date is a blocking error', () {
    final v = validator.validate(_receipt(
      totalCents: 100,
      issuedAt: 'not-a-date',
      items: [_item(totalPriceCents: 100)],
    ));
    expect(v.dateValid, isFalse);
    expect(v.hasBlockingError, isTrue);
  });

  test('empty date is a blocking error', () {
    final v = validator.validate(_receipt(
      totalCents: 100,
      issuedAt: '',
      items: [_item(totalPriceCents: 100)],
    ));
    expect(v.dateValid, isFalse);
  });

  test('a future date is a warning, not blocking (T-22)', () {
    final v = validator.validate(
      _receipt(
        totalCents: 100,
        issuedAt: '2026-12-25T10:00:00-03:00',
        items: [_item(totalPriceCents: 100)],
      ),
      now: DateTime(2026, 12, 23),
    );
    expect(v.dateInFuture, isTrue);
    expect(v.hasBlockingError, isFalse);
    expect(v.hasWarnings, isTrue);
  });

  test('today is not in the future even with a later time of day (T-22)', () {
    final v = validator.validate(
      _receipt(
        totalCents: 100,
        issuedAt: '2026-12-23T23:00:00-03:00',
        items: [_item(totalPriceCents: 100)],
      ),
      now: DateTime(2026, 12, 23, 8),
    );
    expect(v.dateInFuture, isFalse);
    expect(v.hasWarnings, isFalse);
  });

  test('a past date is not in the future (T-22)', () {
    final v = validator.validate(
      _receipt(
        totalCents: 100,
        issuedAt: '2026-12-11T09:17:46-03:00',
        items: [_item(totalPriceCents: 100)],
      ),
      now: DateTime(2026, 12, 23),
    );
    expect(v.dateInFuture, isFalse);
  });
}
