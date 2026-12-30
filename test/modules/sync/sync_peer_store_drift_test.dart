import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/core/database/app_database.dart' as appdb;
import 'package:monatiza/modules/sync/data/sync_peer_store_drift.dart';

void main() {
  late appdb.AppDatabase db;
  late SyncPeerStoreDrift store;

  setUp(() {
    db = appdb.AppDatabase(NativeDatabase.memory());
    store = SyncPeerStoreDrift(db);
  });
  tearDown(() => db.close());

  test('recordPeer inserts a new peer with a provisional name', () async {
    await store.recordPeer('peer-1');

    final rows = await db.select(db.syncPeers).get();
    expect(rows.single.deviceId, 'peer-1');
    expect(rows.single.name, 'peer-1');
    expect(await store.peerIds(), ['peer-1']);
  });

  test('recordPeer does not overwrite an existing name (set in Settings)',
      () async {
    await db.into(db.syncPeers).insert(
          appdb.SyncPeersCompanion.insert(
            deviceId: 'peer-1',
            name: 'Celular da Ana',
          ),
        );

    await store.recordPeer('peer-1');

    final row = (await db.select(db.syncPeers).get()).single;
    expect(row.name, 'Celular da Ana', reason: 'a user-set name is preserved');
  });

  test('recordPeer is idempotent', () async {
    await store.recordPeer('peer-1');
    await store.recordPeer('peer-1');
    expect((await db.select(db.syncPeers).get()).length, 1);
  });

  test('peers lists every known device with its name', () async {
    await store.recordPeer('peer-1');
    await store.recordPeer('peer-2');

    final peers = await store.peers();
    expect(peers.map((p) => p.deviceId).toSet(), {'peer-1', 'peer-2'});
    expect(peers.every((p) => p.name == p.deviceId), isTrue);
  });

  test('rename changes the stored name without touching others', () async {
    await store.recordPeer('peer-1');

    await store.rename('peer-1', 'Celular da Ana');

    final peers = await store.peers();
    expect(peers.single.name, 'Celular da Ana');
    // The name set here survives a later recordPeer (T-17, D-63).
    await store.recordPeer('peer-1');
    expect((await store.peers()).single.name, 'Celular da Ana');
  });

  test('a freshly recorded peer has no last_sync_at (T-26)', () async {
    await store.recordPeer('peer-1');
    expect((await store.peers()).single.lastSyncAt, isNull);
  });

  test('markSynced sets last_sync_at, creating the row if needed', () async {
    await store.markSynced('peer-1', '2026-12-29T10:30:00');

    final row = (await store.peers()).single;
    expect(row.deviceId, 'peer-1');
    expect(row.lastSyncAt, '2026-12-29T10:30:00');

    // A later sync overwrites it with the newer time.
    await store.markSynced('peer-1', '2026-12-29T12:00:00');
    expect((await store.peers()).single.lastSyncAt, '2026-12-29T12:00:00');
  });

  test('markSynced keeps a name already set in Settings', () async {
    await store.recordPeer('peer-1');
    await store.rename('peer-1', 'Celular da Ana');

    await store.markSynced('peer-1', '2026-12-29T10:30:00');

    final row = (await store.peers()).single;
    expect(row.name, 'Celular da Ana');
    expect(row.lastSyncAt, '2026-12-29T10:30:00');
  });

  test('watchPeers emits the current peers and updates on change', () async {
    final emissions = <List<String>>[];
    final sub = store.watchPeers().listen(
          (peers) => emissions.add([for (final p in peers) p.deviceId]),
        );

    await store.recordPeer('peer-1');
    await store.recordPeer('peer-2');
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await sub.cancel();

    expect(emissions.first, isEmpty); // initial empty table
    expect(emissions.last.toSet(), {'peer-1', 'peer-2'});
  });
}
