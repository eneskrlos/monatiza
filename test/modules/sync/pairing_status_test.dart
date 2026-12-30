import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/modules/sync/domain/pairing_status.dart';
import 'package:monatiza/modules/sync/domain/sync_peer_store.dart';

SyncPeerInfo _peer(String id, {String? name, String? lastSyncAt}) =>
    (deviceId: id, name: name ?? id, lastSyncAt: lastSyncAt);

void main() {
  test('not paired when there is no secret', () {
    expect(
      pairingStatusOf(isPaired: false, peers: const []),
      PairingStatus.notPaired,
    );
  });

  test('waiting for peer: paired but no peer registered (generated the QR)', () {
    expect(
      pairingStatusOf(isPaired: true, peers: const []),
      PairingStatus.waitingForPeer,
    );
  });

  test('paired not synced: a peer is registered but never synced', () {
    expect(
      pairingStatusOf(isPaired: true, peers: [_peer('p1')]),
      PairingStatus.pairedNotSynced,
    );
  });

  test('synced: at least one peer has a last_sync_at', () {
    expect(
      pairingStatusOf(
        isPaired: true,
        peers: [_peer('p1', lastSyncAt: '2026-12-29T10:30:00')],
      ),
      PairingStatus.synced,
    );
  });

  test('lastSyncAtOf returns the most recent sync time', () {
    final peers = [
      _peer('p1', lastSyncAt: '2026-12-29T10:30:00'),
      _peer('p2', lastSyncAt: '2026-12-29T12:00:00'),
      _peer('p3'),
    ];
    expect(lastSyncAtOf(peers), '2026-12-29T12:00:00');
  });

  test('lastSyncAtOf is null when no peer has synced', () {
    expect(lastSyncAtOf([_peer('p1'), _peer('p2')]), isNull);
  });
}
