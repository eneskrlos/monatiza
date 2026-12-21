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
}
