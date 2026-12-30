import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/modules/sync/domain/sync_tie_break.dart';

void main() {
  const small = 'aaaa-1111';
  const large = 'zzzz-9999';

  test('automatic: the larger id yields when the peer is already exchanging',
      () {
    expect(
      shouldYieldToPeer(
        auto: true,
        ownDeviceId: large,
        peerDeviceId: small,
        peerAlreadyExchanging: true,
      ),
      isTrue,
    );
  });

  test('automatic: the smaller id never yields', () {
    expect(
      shouldYieldToPeer(
        auto: true,
        ownDeviceId: small,
        peerDeviceId: large,
        peerAlreadyExchanging: true,
      ),
      isFalse,
    );
  });

  test('automatic: no yield when the peer is not exchanging yet', () {
    expect(
      shouldYieldToPeer(
        auto: true,
        ownDeviceId: large,
        peerDeviceId: small,
        peerAlreadyExchanging: false,
      ),
      isFalse,
    );
  });

  test('manual/diagnosis: never yields, even as the larger id', () {
    expect(
      shouldYieldToPeer(
        auto: false,
        ownDeviceId: large,
        peerDeviceId: small,
        peerAlreadyExchanging: true,
      ),
      isFalse,
    );
  });

  test('only one of the two sides yields, so exactly one exchange runs', () {
    // Both see the other as already exchanging (the simultaneous case).
    final largeYields = shouldYieldToPeer(
      auto: true,
      ownDeviceId: large,
      peerDeviceId: small,
      peerAlreadyExchanging: true,
    );
    final smallYields = shouldYieldToPeer(
      auto: true,
      ownDeviceId: small,
      peerDeviceId: large,
      peerAlreadyExchanging: true,
    );
    expect(largeYields, isTrue);
    expect(smallYields, isFalse);
  });
}
