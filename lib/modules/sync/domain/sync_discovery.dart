import 'package:monatiza/modules/sync/domain/sync_session.dart';

/// Announces this phone and finds the other on the LAN (RF-10.2). The concrete
/// implementation uses `bonsoir` (mDNS); it lives behind this interface so the
/// surrounding logic can be tested with a fake.
abstract interface class SyncDiscovery {
  /// Advertises this phone's sync service on [port], carrying [deviceId] in the
  /// TXT attributes so peers can identify it.
  Future<void> advertise({required int port, required String deviceId});

  /// Resolved peers as they appear. Our own advertisement ([ownDeviceId]) is
  /// filtered out.
  Stream<DiscoveredPeer> discover({required String ownDeviceId});

  /// Stops advertising and browsing and releases resources.
  Future<void> stop();
}

/// mDNS service type for the household sync (RF-10.2).
const String kSyncServiceType = '_financas._tcp';
