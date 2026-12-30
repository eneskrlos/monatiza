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

  /// Stops advertising (the broadcast) and releases its resources. Browsing is
  /// independent: each [discover]/[browseDiagnostic] stream stops its own
  /// discovery when it is cancelled, so this never cuts an in-flight browse
  /// (T-26).
  Future<void> stop();

  /// Like [discover], but surfaces each mDNS browsing step (found, resolved,
  /// resolve-failed) instead of only final resolved peers, for the T-26
  /// diagnosis screen. Carries nothing sensitive.
  Stream<SyncDiscoveryEvent> browseDiagnostic({required String ownDeviceId});
}

/// A step of the diagnostic browse (T-26).
enum SyncDiscoveryPhase { browsing, serviceFound, serviceResolved, resolveFailed }

/// One diagnostic browsing event. [peer] is set only on [serviceResolved];
/// [detail] is a short, non-sensitive note (never a secret or QR content).
class SyncDiscoveryEvent {
  const SyncDiscoveryEvent(this.phase, {this.peer, this.detail});

  final SyncDiscoveryPhase phase;
  final DiscoveredPeer? peer;
  final String? detail;
}

/// mDNS service type for the household sync (RF-10.2).
const String kSyncServiceType = '_financas._tcp';
