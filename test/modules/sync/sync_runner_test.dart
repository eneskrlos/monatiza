import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/modules/sync/data/sync_runner.dart';
import 'package:monatiza/modules/sync/data/sync_session_service.dart';

/// Minimal [SyncSessionService] double: only [syncNow] is part of the public
/// interface, so nothing else needs overriding.
class _FakeService implements SyncSessionService {
  _FakeService(this._attempt);
  final SyncAttempt _attempt;
  int calls = 0;

  bool? lastAuto;

  @override
  Future<SyncAttempt> syncNow({
    bool auto = false,
    Duration timeout = const Duration(seconds: 20),
    int maxAttempts = 3,
  }) async {
    calls++;
    lastAuto = auto;
    return _attempt;
  }
}

void main() {
  test('runManual runs the service and reports its attempt', () async {
    final service = _FakeService(const SyncConnected('peer', pulled: 2));
    final runner = SyncRunner(
      service: () async => service,
      hasNetwork: () async => false, // manual ignores the network check
    );

    final run = await runner.runManual();

    expect(run, isA<SyncRunDone>());
    expect((run as SyncRunDone).attempt, isA<SyncConnected>());
    expect(service.calls, 1);
    expect(service.lastAuto, isFalse); // manual run is not auto (no tie-break)
  });

  test('runAuto asks the service for an automatic run (tie-break applies)',
      () async {
    final service = _FakeService(const SyncNoPeerFound());
    final runner = SyncRunner(
      service: () async => service,
      hasNetwork: () async => true,
    );

    await runner.runAuto();

    expect(service.lastAuto, isTrue);
  });

  test('runAuto skips when there is no network and does not load the service',
      () async {
    var loaded = false;
    final runner = SyncRunner(
      service: () async {
        loaded = true;
        return _FakeService(const SyncNoPeerFound());
      },
      hasNetwork: () async => false,
    );

    final run = await runner.runAuto();

    expect(run, isA<SyncRunSkippedNoNetwork>());
    expect(loaded, isFalse);
  });

  test('a second run is skipped while one is already in progress', () async {
    // The loader hangs so the first run stays in progress (_running == true).
    final gate = Completer<SyncSessionService>();
    final runner = SyncRunner(
      service: () => gate.future,
      hasNetwork: () async => true,
      logError: (_, _) {},
    );

    final first = runner.runManual(); // suspends awaiting the loader
    expect(runner.isRunning, isTrue);

    final second = await runner.runAuto();
    expect(second, isA<SyncRunSkippedBusy>());

    // Release the first run so no future is left dangling.
    gate.completeError(StateError('cleanup'));
    expect(await first, isA<SyncRunFailed>());
    expect(runner.isRunning, isFalse);
  });

  test('an unexpected error is caught, logged and never thrown', () async {
    Object? logged;
    final runner = SyncRunner(
      service: () async => throw StateError('boom'),
      hasNetwork: () async => true,
      logError: (error, _) => logged = error,
    );

    final run = await runner.runAuto();

    expect(run, isA<SyncRunFailed>());
    expect(logged, isA<StateError>());
    expect(runner.isRunning, isFalse);
  });
}
