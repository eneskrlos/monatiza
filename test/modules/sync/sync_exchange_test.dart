import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/core/database/app_database.dart';
import 'package:monatiza/core/sync/device_identity.dart';
import 'package:monatiza/core/sync/hlc.dart';
import 'package:monatiza/core/sync/hlc_clock.dart';
import 'package:monatiza/modules/sync/data/sync_client.dart';
import 'package:monatiza/modules/sync/data/sync_exchange.dart';
import 'package:monatiza/modules/sync/data/sync_peer_store_drift.dart';
import 'package:monatiza/modules/sync/data/sync_server.dart';
import 'package:monatiza/modules/sync/domain/pairing_secret_store.dart';
import 'package:monatiza/modules/sync/domain/sync_session.dart';

// REAL loopback sockets + two in-memory databases, one per simulated phone, so
// the Flutter test binding must NOT be initialised (it stubs HttpClient).

class _FixedIdentity extends DeviceIdentity {
  _FixedIdentity(this._id);
  final String _id;
  @override
  Future<String> getOrCreate() async => _id;
}

class _FakeSecrets implements PairingSecretStore {
  _FakeSecrets(this.secret);
  Uint8List? secret;
  @override
  Future<void> save(Uint8List value) async => secret = value;
  @override
  Future<Uint8List?> read() async => secret;
  @override
  Future<bool> hasSecret() async => secret != null;
  @override
  Future<void> clear() async => secret = null;
}

Uint8List _secret() =>
    Uint8List.fromList(List<int>.generate(32, (i) => i * 3 % 256));

Future<void> _seedCategory(
  AppDatabase db, {
  required String id,
  required String name,
  required String updatedAt,
  required String updatedBy,
}) {
  return db.into(db.categories).insert(
        CategoriesCompanion.insert(
          id: id,
          name: name,
          updatedAt: updatedAt,
          updatedBy: updatedBy,
        ),
      );
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('one exchange moves rows both ways and advances the watermarks',
      () async {
    final secret = _secret();

    // Server phone.
    final dbS = AppDatabase(NativeDatabase.memory());
    final peersS = SyncPeerStoreDrift(dbS);
    final exchangeS = SyncExchange(
      db: dbS,
      clock: HlcClock(Hlc.initial('server-id')),
      peers: peersS,
      deviceId: 'server-id',
    );
    await _seedCategory(dbS,
        id: 's1', name: 'Mercado', updatedAt: '005-0000-server', updatedBy: 'server-id');

    // Client phone.
    final dbC = AppDatabase(NativeDatabase.memory());
    final peersC = SyncPeerStoreDrift(dbC);
    final exchangeC = SyncExchange(
      db: dbC,
      clock: HlcClock(Hlc.initial('client-id')),
      peers: peersC,
      deviceId: 'client-id',
    );
    await _seedCategory(dbC,
        id: 'c1', name: 'Farmácia', updatedAt: '006-0000-client', updatedBy: 'client-id');

    addTearDown(dbS.close);
    addTearDown(dbC.close);

    final server = SyncServer(
      secretStore: _FakeSecrets(secret),
      deviceIdentity: _FixedIdentity('server-id'),
      peerStore: peersS,
      exchange: exchangeS,
    );
    final port = await server.start();
    addTearDown(server.stop);

    final client = SyncClient(
      secretStore: _FakeSecrets(secret),
      deviceIdentity: _FixedIdentity('client-id'),
      peerStore: peersC,
      exchange: exchangeC,
    );

    final peer =
        DiscoveredPeer(deviceId: 'server-id', host: '127.0.0.1', port: port);
    final session = await client.connect(peer);
    final counts = await client.exchange(peer, session);

    // The client pushed its one row.
    expect(counts.pushed, 1);

    // Each phone now holds both categories.
    final serverIds =
        (await dbS.select(dbS.categories).get()).map((c) => c.id).toSet();
    final clientIds =
        (await dbC.select(dbC.categories).get()).map((c) => c.id).toSet();
    expect(serverIds, {'s1', 'c1'});
    expect(clientIds, {'s1', 'c1'});

    // Watermarks advanced so a second exchange would move nothing new.
    expect(await peersC.lastHlcSent('server-id'), '006-0000-client');
    expect(await peersC.lastHlcReceived('server-id'), isNotNull);
    expect(await peersS.lastHlcReceived('client-id'), '006-0000-client');
  });

  test('a second exchange with no changes moves nothing', () async {
    final secret = _secret();

    final dbS = AppDatabase(NativeDatabase.memory());
    final peersS = SyncPeerStoreDrift(dbS);
    final exchangeS = SyncExchange(
      db: dbS,
      clock: HlcClock(Hlc.initial('server-id')),
      peers: peersS,
      deviceId: 'server-id',
    );
    await _seedCategory(dbS,
        id: 's1', name: 'Mercado', updatedAt: '005-0000-server', updatedBy: 'server-id');

    final dbC = AppDatabase(NativeDatabase.memory());
    final peersC = SyncPeerStoreDrift(dbC);
    final exchangeC = SyncExchange(
      db: dbC,
      clock: HlcClock(Hlc.initial('client-id')),
      peers: peersC,
      deviceId: 'client-id',
    );

    addTearDown(dbS.close);
    addTearDown(dbC.close);

    final server = SyncServer(
      secretStore: _FakeSecrets(secret),
      deviceIdentity: _FixedIdentity('server-id'),
      peerStore: peersS,
      exchange: exchangeS,
    );
    final port = await server.start();
    addTearDown(server.stop);

    final client = SyncClient(
      secretStore: _FakeSecrets(secret),
      deviceIdentity: _FixedIdentity('client-id'),
      peerStore: peersC,
      exchange: exchangeC,
    );

    final peer =
        DiscoveredPeer(deviceId: 'server-id', host: '127.0.0.1', port: port);

    final first = await client.exchange(peer, await client.connect(peer));
    expect(first.pulled, 1); // pulled s1

    final second = await client.exchange(peer, await client.connect(peer));
    expect(second.pulled, 0);
    expect(second.pushed, 0);
  });
}
