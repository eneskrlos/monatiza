import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint;

import 'package:monatiza/core/sync/device_identity.dart';
import 'package:monatiza/modules/sync/data/sync_server.dart';
import 'package:monatiza/modules/sync/domain/pairing_secret_store.dart';
import 'package:monatiza/modules/sync/domain/sync_discovery.dart';

/// Keeps this phone reachable for sync the whole time the app is in the
/// foreground and paired (T-26, D-76). It owns the long-lived local HTTP server
/// and the mDNS advertisement, so a peer that discovers us can always connect.
/// The previous design opened the server only for the span of each attempt,
/// which is why the peer's socket was almost always closed when the other phone
/// connected (connection refused).
///
/// Lifecycle (driven from the app root and the pairing screens):
///  * [start] when the app is in the foreground and a pairing secret is stored —
///    including the "waiting for the other phone" state, right after the QR is
///    generated or scanned, without reopening the app. Idempotent: repeated
///    calls refresh the advertisement without opening a second socket.
///  * [stop] when the app is paused/detached (never on `inactive`), or on
///    unpair.
///
/// It also re-advertises when the phone's wifi/IP changes while the app stays
/// open, so the new address is announced without reopening the app. The server
/// binds to `anyIPv4`, so it keeps serving across an address change without a
/// rebind.
class SyncPresence {
  SyncPresence({
    required Future<SyncServer> Function() server,
    required SyncDiscovery discovery,
    required PairingSecretStore secretStore,
    required DeviceIdentity deviceIdentity,
    Duration networkCheck = const Duration(seconds: 10),
  })  : _serverLoader = server,
        _lan = discovery,
        _secrets = secretStore,
        _identity = deviceIdentity,
        _reannounceEvery = networkCheck;

  final Future<SyncServer> Function() _serverLoader;
  final SyncDiscovery _lan;
  final PairingSecretStore _secrets;
  final DeviceIdentity _identity;
  final Duration _reannounceEvery;

  SyncServer? _server;
  Timer? _networkTimer;
  String? _lastIp;
  bool _active = false;
  Future<void>? _starting;

  /// Whether the server is up and we are advertising.
  bool get active => _active;

  /// The advertised/bound port, or null when inactive.
  int? get port => _server?.port;

  /// True while an inbound exchange with [peerId] is open. Used by the
  /// simultaneous-sync tie-break: if the peer is already syncing us as a client,
  /// we do not also start as a client toward it (T-26).
  bool isServing(String peerId) => _server?.isExchangingWith(peerId) ?? false;

  /// Brings the server up and starts (or refreshes) the advertisement, when a
  /// pairing secret is stored. A no-op when not paired. Idempotent and safe to
  /// call on every resume; two quick calls leave a single socket and a single
  /// advertisement.
  Future<void> start() {
    final inFlight = _starting;
    if (inFlight != null) return inFlight;
    final run = _start();
    _starting = run;
    return run.whenComplete(() => _starting = null);
  }

  Future<void> _start() async {
    if (!await _secrets.hasSecret()) return; // only when paired
    final deviceId = await _identity.getOrCreate();
    final server = _server ??= await _serverLoader();
    final port = await server.start();
    _lastIp = await _localIp();
    await _lan.advertise(port: port, deviceId: deviceId);
    _active = true;
    _networkTimer ??=
        Timer.periodic(_reannounceEvery, (_) => unawaited(_checkNetwork()));
    debugPrint('[sync-presence] advertising on port $port');
  }

  /// Stops advertising and closes the server. Called on paused/detached and on
  /// unpair. Idempotent.
  Future<void> stop() async {
    _networkTimer?.cancel();
    _networkTimer = null;
    _active = false;
    _lastIp = null;
    await _lan.stop();
    await _server?.stop();
  }

  Future<void> _checkNetwork() async {
    if (!_active) return;
    final ip = await _localIp();
    if (ip == _lastIp) return;
    _lastIp = ip;
    final server = _server;
    final port = server?.port;
    if (server == null || !server.isRunning || port == null) return;
    final deviceId = await _identity.getOrCreate();
    await _lan.advertise(port: port, deviceId: deviceId);
    debugPrint('[sync-presence] network changed, re-advertising');
  }

  Future<String?> _localIp() async {
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      for (final ni in interfaces) {
        for (final a in ni.addresses) {
          if (!a.isLoopback) return a.address;
        }
      }
    } on Object {
      // No network information available right now.
    }
    return null;
  }
}
