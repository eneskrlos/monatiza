import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint;

import 'package:monatiza/core/sync/device_identity.dart';
import 'package:monatiza/modules/sync/data/sync_client.dart';
import 'package:monatiza/modules/sync/data/sync_presence.dart';
import 'package:monatiza/modules/sync/domain/pairing_secret_store.dart';
import 'package:monatiza/modules/sync/domain/sync_discovery.dart';
import 'package:monatiza/modules/sync/domain/sync_session.dart';

/// The stages the T-26 diagnosis walks through, in order. Temporary: the
/// detailed logs behind it are removed when the task closes.
enum DiagStage {
  localNetwork,
  advertise,
  discovery,
  resolution,
  tcp,
  handshake,
  exchange,
}

/// Outcome of a stage.
enum DiagStatus { pending, running, ok, error }

/// One stage result, shown as a row on the diagnosis screen. [detail] is always
/// non-sensitive (an IP, host:port, counts or an error reason) — never a secret,
/// a pairing key, the QR content or any expense data.
class DiagStep {
  const DiagStep(this.stage, {this.status = DiagStatus.pending, this.detail, this.at});

  final DiagStage stage;
  final DiagStatus status;
  final String? detail;
  final DateTime? at;

  DiagStep _with(DiagStatus status, {String? detail}) =>
      DiagStep(stage, status: status, detail: detail, at: DateTime.now());
}

/// Runs the LAN sync end-to-end, one stage at a time, reporting each so the
/// cause of a failure is visible on the real phones (T-26). It reuses the real
/// discovery/handshake/exchange code — it does not change the network logic.
class SyncDiagnostics {
  SyncDiagnostics({
    required SyncPresence presence,
    required SyncDiscovery discovery,
    required SyncClient client,
    required PairingSecretStore secretStore,
    required DeviceIdentity deviceIdentity,
  })  : _reach = presence,
        _lan = discovery,
        _connector = client,
        _secrets = secretStore,
        _identity = deviceIdentity;

  final SyncPresence _reach;
  final SyncDiscovery _lan;
  final SyncClient _connector;
  final PairingSecretStore _secrets;
  final DeviceIdentity _identity;

  /// Emits the full stage list each time a stage changes.
  Stream<List<DiagStep>> run({
    Duration timeout = const Duration(seconds: 8),
  }) async* {
    final steps = <DiagStage, DiagStep>{
      for (final s in DiagStage.values) s: DiagStep(s),
    };
    List<DiagStep> snapshot() => DiagStage.values.map((s) => steps[s]!).toList();

    try {
      yield snapshot();

      final ownId = await _identity.getOrCreate();

      // 1 — local network / IP.
      steps[DiagStage.localNetwork] =
          steps[DiagStage.localNetwork]!._with(DiagStatus.running);
      yield snapshot();
      final ip = await _localIp();
      if (ip == null) {
        steps[DiagStage.localNetwork] = steps[DiagStage.localNetwork]!
            ._with(DiagStatus.error, detail: 'sem IP local (wifi?)');
        debugPrint('[sync-diag] no local IPv4');
        yield snapshot();
        return;
      }
      steps[DiagStage.localNetwork] =
          steps[DiagStage.localNetwork]!._with(DiagStatus.ok, detail: ip);
      debugPrint('[sync-diag] local IP $ip');
      yield snapshot();

      // 2 — make sure the long-lived server and advertisement are up. Presence
      // owns them (T-26); the diagnosis only checks them, it never opens or
      // closes a server of its own.
      steps[DiagStage.advertise] =
          steps[DiagStage.advertise]!._with(DiagStatus.running);
      yield snapshot();
      final int? port;
      try {
        await _reach.start();
        port = _reach.port;
      } catch (e) {
        steps[DiagStage.advertise] = steps[DiagStage.advertise]!
            ._with(DiagStatus.error, detail: _short(e));
        debugPrint('[sync-diag] advertise error: $e');
        yield snapshot();
        return;
      }
      if (port == null) {
        steps[DiagStage.advertise] = steps[DiagStage.advertise]!
            ._with(DiagStatus.error, detail: 'servidor não ativo');
        debugPrint('[sync-diag] presence not active');
        yield snapshot();
        return;
      }
      steps[DiagStage.advertise] = steps[DiagStage.advertise]!
          ._with(DiagStatus.ok, detail: 'porta $port');
      yield snapshot();

      // 3 & 4 — discovery (found) and resolution (host/port).
      steps[DiagStage.discovery] =
          steps[DiagStage.discovery]!._with(DiagStatus.running);
      yield snapshot();
      DiscoveredPeer? peer;
      try {
        await for (final e
            in _lan.browseDiagnostic(ownDeviceId: ownId).timeout(timeout)) {
          switch (e.phase) {
            case SyncDiscoveryPhase.browsing:
              break;
            case SyncDiscoveryPhase.serviceFound:
              steps[DiagStage.discovery] = steps[DiagStage.discovery]!
                  ._with(DiagStatus.ok, detail: 'serviço encontrado');
              steps[DiagStage.resolution] =
                  steps[DiagStage.resolution]!._with(DiagStatus.running);
              yield snapshot();
            case SyncDiscoveryPhase.serviceResolved:
              peer = e.peer;
              steps[DiagStage.discovery] =
                  steps[DiagStage.discovery]!._with(DiagStatus.ok);
              steps[DiagStage.resolution] = steps[DiagStage.resolution]!
                  ._with(DiagStatus.ok, detail: '${peer!.host}:${peer.port}');
              yield snapshot();
            case SyncDiscoveryPhase.resolveFailed:
              steps[DiagStage.resolution] = steps[DiagStage.resolution]!
                  ._with(DiagStatus.error, detail: 'falha ao resolver');
              yield snapshot();
          }
          if (peer != null) break;
        }
      } on TimeoutException {
        if (steps[DiagStage.discovery]!.status != DiagStatus.ok) {
          steps[DiagStage.discovery] = steps[DiagStage.discovery]!
              ._with(DiagStatus.error, detail: 'nenhum serviço em ${timeout.inSeconds}s');
        } else if (steps[DiagStage.resolution]!.status != DiagStatus.ok) {
          steps[DiagStage.resolution] = steps[DiagStage.resolution]!
              ._with(DiagStatus.error, detail: 'tempo esgotado');
        }
        debugPrint('[sync-diag] discovery/resolution timeout');
        yield snapshot();
      }
      if (peer == null) return;

      // 5 — TCP connect.
      steps[DiagStage.tcp] = steps[DiagStage.tcp]!._with(DiagStatus.running);
      yield snapshot();
      try {
        final socket = await Socket.connect(peer.host, peer.port,
            timeout: const Duration(seconds: 5));
        socket.destroy();
      } catch (e) {
        steps[DiagStage.tcp] =
            steps[DiagStage.tcp]!._with(DiagStatus.error, detail: _short(e));
        debugPrint('[sync-diag] tcp error: $e');
        yield snapshot();
        return;
      }
      steps[DiagStage.tcp] = steps[DiagStage.tcp]!
          ._with(DiagStatus.ok, detail: '${peer.host}:${peer.port}');
      yield snapshot();

      // 6 — handshake.
      steps[DiagStage.handshake] =
          steps[DiagStage.handshake]!._with(DiagStatus.running);
      yield snapshot();
      if (!await _secrets.hasSecret()) {
        steps[DiagStage.handshake] = steps[DiagStage.handshake]!
            ._with(DiagStatus.error, detail: 'não pareado');
        yield snapshot();
        return;
      }
      final SecureSession session;
      try {
        session = await _connector.connect(peer);
      } catch (e) {
        steps[DiagStage.handshake] =
            steps[DiagStage.handshake]!._with(DiagStatus.error, detail: _short(e));
        debugPrint('[sync-diag] handshake error: $e');
        yield snapshot();
        return;
      }
      steps[DiagStage.handshake] =
          steps[DiagStage.handshake]!._with(DiagStatus.ok);
      yield snapshot();

      // 7 — exchange.
      steps[DiagStage.exchange] =
          steps[DiagStage.exchange]!._with(DiagStatus.running);
      yield snapshot();
      try {
        final counts = await _connector.exchange(peer, session);
        steps[DiagStage.exchange] = steps[DiagStage.exchange]!._with(
            DiagStatus.ok,
            detail: '↓${counts.pulled} ↑${counts.pushed}');
      } catch (e) {
        steps[DiagStage.exchange] =
            steps[DiagStage.exchange]!._with(DiagStatus.error, detail: _short(e));
        debugPrint('[sync-diag] exchange error: $e');
      }
      yield snapshot();
    } finally {
      // Nothing to tear down: presence owns the server and the advertisement
      // (so the diagnosis must not stop them), and each browse stops its own
      // discovery when its stream is cancelled (T-26).
    }
  }

  Future<String?> _localIp() async {
    final interfaces = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
      includeLoopback: false,
    );
    for (final ni in interfaces) {
      for (final a in ni.addresses) {
        if (!a.isLoopback) return a.address;
      }
    }
    return null;
  }

  /// A short, non-sensitive error label (type + first line of the message).
  String _short(Object e) {
    final text = e.toString().split('\n').first;
    return text.length <= 120 ? text : '${text.substring(0, 120)}…';
  }
}
