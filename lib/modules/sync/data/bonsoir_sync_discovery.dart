import 'dart:async';

import 'package:bonsoir/bonsoir.dart';
import 'package:flutter/foundation.dart' show debugPrint;

import 'package:monatiza/modules/sync/domain/sync_discovery.dart';
import 'package:monatiza/modules/sync/domain/sync_session.dart';

/// [SyncDiscovery] backed by `bonsoir` (Android NSD / Bonjour mDNS). Only the
/// real devices exercise this; the logic that consumes it is tested with a
/// fake. The device id travels in the service TXT attribute `device`.
class BonsoirSyncDiscovery implements SyncDiscovery {
  BonsoirBroadcast? _broadcast;

  @override
  Future<void> advertise({required int port, required String deviceId}) async {
    await _broadcast?.stop();
    final broadcast = BonsoirBroadcast(
      service: BonsoirService(
        name: 'Monatiza',
        type: kSyncServiceType,
        port: port,
        attributes: {'device': deviceId, 'v': '1'},
      ),
    );
    _broadcast = broadcast;
    await broadcast.initialize();
    await broadcast.start();
  }

  @override
  Stream<DiscoveredPeer> discover({required String ownDeviceId}) async* {
    // A browse is self-contained: it owns its own BonsoirDiscovery and stops it
    // when the consumer cancels (e.g. `.first` or a timeout). It never touches
    // the advertisement, so pausing/cancelling a browse cannot take this phone
    // off the air, and [stop] (advertising) cannot cut an in-flight browse
    // (T-26).
    final discovery = BonsoirDiscovery(type: kSyncServiceType);
    await discovery.initialize();
    await discovery.start();
    try {
      final events = discovery.eventStream;
      if (events == null) return;

      await for (final event in events) {
        if (event is BonsoirDiscoveryServiceFoundEvent) {
          // Resolution fills in host addresses and port.
          await event.service.resolve(discovery.serviceResolver);
        } else if (event is BonsoirDiscoveryServiceResolvedEvent) {
          final peer = _toPeer(event.service, ownDeviceId);
          if (peer != null) yield peer;
        }
      }
    } finally {
      await discovery.stop();
    }
  }

  @override
  Stream<SyncDiscoveryEvent> browseDiagnostic({
    required String ownDeviceId,
  }) async* {
    final discovery = BonsoirDiscovery(type: kSyncServiceType);
    await discovery.initialize();
    await discovery.start();
    debugPrint('[sync-diag] browsing $kSyncServiceType');
    yield const SyncDiscoveryEvent(SyncDiscoveryPhase.browsing);
    try {
      final events = discovery.eventStream;
      if (events == null) return;

      await for (final event in events) {
        if (event is BonsoirDiscoveryServiceFoundEvent) {
          final device = event.service.attributes['device'];
          if (device == ownDeviceId) continue; // our own advertisement
          debugPrint('[sync-diag] found name=${event.service.name} '
              'dev=${_short(device)}');
          yield SyncDiscoveryEvent(SyncDiscoveryPhase.serviceFound,
              detail: _short(device));
          // Resolution fills in host addresses and port (resolve() is called).
          await event.service.resolve(discovery.serviceResolver);
        } else if (event is BonsoirDiscoveryServiceResolvedEvent) {
          final peer = _toPeer(event.service, ownDeviceId);
          if (peer == null) continue;
          debugPrint('[sync-diag] resolved host=${peer.host} port=${peer.port}');
          yield SyncDiscoveryEvent(SyncDiscoveryPhase.serviceResolved,
              peer: peer);
        } else if (event is BonsoirDiscoveryServiceResolveFailedEvent) {
          debugPrint('[sync-diag] resolve failed');
          yield const SyncDiscoveryEvent(SyncDiscoveryPhase.resolveFailed,
              detail: 'resolve failed');
        }
      }
    } finally {
      await discovery.stop();
    }
  }

  /// Short, non-sensitive label for a device id (a UUID travels in plaintext on
  /// the LAN already; this only keeps the diagnostic screen tidy).
  String _short(String? deviceId) {
    if (deviceId == null || deviceId.isEmpty) return '?';
    return deviceId.length <= 8 ? deviceId : '${deviceId.substring(0, 8)}…';
  }

  DiscoveredPeer? _toPeer(BonsoirService service, String ownDeviceId) {
    final deviceId = service.attributes['device'];
    if (deviceId == null || deviceId.isEmpty || deviceId == ownDeviceId) {
      return null; // not ours, or our own advertisement
    }
    if (service.hostAddresses.isEmpty) return null;
    return DiscoveredPeer(
      deviceId: deviceId,
      host: service.hostAddresses.first,
      port: service.port,
    );
  }

  /// Stops advertising (the broadcast). Browsing is not touched: each browse
  /// stops its own discovery when its stream is cancelled.
  @override
  Future<void> stop() async {
    await _broadcast?.stop();
    _broadcast = null;
  }
}
