import 'dart:developer' as developer;
import 'dart:io';

import 'package:monatiza/modules/sync/data/sync_session_service.dart';

/// Outcome of a [SyncRunner] run.
sealed class SyncRun {
  const SyncRun();
}

/// The sync ran; [attempt] is its result.
class SyncRunDone extends SyncRun {
  const SyncRunDone(this.attempt);
  final SyncAttempt attempt;
}

/// Skipped because a sync was already in progress (manual or automatic).
class SyncRunSkippedBusy extends SyncRun {
  const SyncRunSkippedBusy();
}

/// Skipped because there is no network (automatic run only).
class SyncRunSkippedNoNetwork extends SyncRun {
  const SyncRunSkippedNoNetwork();
}

/// An unexpected error was caught and logged.
class SyncRunFailed extends SyncRun {
  const SyncRunFailed();
}

/// Serialises sync attempts so a manual "Sincronizar agora" and the automatic
/// on-open sync (RF-10.6) never overlap. A single instance is shared via a
/// provider, so [_running] is the one source of truth.
class SyncRunner {
  SyncRunner({
    required Future<SyncSessionService> Function() service,
    Future<bool> Function()? hasNetwork,
    void Function(Object error, StackTrace stack)? logError,
  })  : _serviceLoader = service,
        _hasNetwork = hasNetwork ?? _defaultHasNetwork,
        _logError = logError ?? _defaultLog;

  final Future<SyncSessionService> Function() _serviceLoader;
  final Future<bool> Function() _hasNetwork;
  final void Function(Object, StackTrace) _logError;

  bool _running = false;

  /// Whether a sync is in progress right now.
  bool get isRunning => _running;

  /// Takes the shared lock for an external runner (the T-26 diagnosis), so it
  /// never overlaps a manual or automatic sync. Returns false when a sync is
  /// already running; the caller must [release] it when done.
  bool tryAcquire() {
    if (_running) return false;
    _running = true;
    return true;
  }

  /// Releases the lock taken with [tryAcquire].
  void release() => _running = false;

  /// Manual "Sincronizar agora". Skipped only when a sync is already running.
  Future<SyncRun> runManual() => _run(auto: false);

  /// Automatic run on app open: skipped silently when a sync is already running
  /// or there is no network; unexpected errors are logged, never thrown.
  Future<SyncRun> runAuto() => _run(auto: true);

  Future<SyncRun> _run({required bool auto}) async {
    if (_running) return const SyncRunSkippedBusy();
    if (auto && !await _hasNetwork()) return const SyncRunSkippedNoNetwork();
    _running = true;
    try {
      final service = await _serviceLoader();
      return SyncRunDone(await service.syncNow(auto: auto));
    } on Object catch (error, stack) {
      _logError(error, stack);
      return const SyncRunFailed();
    } finally {
      _running = false;
    }
  }

  static Future<bool> _defaultHasNetwork() async {
    try {
      final interfaces = await NetworkInterface.list(
        includeLoopback: false,
        type: InternetAddressType.IPv4,
      );
      return interfaces.any((i) => i.addresses.isNotEmpty);
    } on Object {
      return false;
    }
  }

  static void _defaultLog(Object error, StackTrace stack) {
    developer.log('sync failed', name: 'sync', error: error, stackTrace: stack);
  }
}
