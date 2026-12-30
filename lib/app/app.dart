import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/app/database_locked_screen.dart';
import 'package:monatiza/app/router.dart';
import 'package:monatiza/core/database/database_providers.dart';
import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/core/ui/theme.dart';
import 'package:monatiza/modules/app_lock/app_lock.dart';
import 'package:monatiza/modules/sync/sync.dart';

/// Root widget of the application.
///
/// - State management: Riverpod (the router comes from [goRouterProvider]).
/// - Navigation: go_router.
/// - UI: Forui, with the theme following the system brightness.
/// - UI language: Brazilian Portuguese (pt_BR).
class MonatizaApp extends ConsumerStatefulWidget {
  const MonatizaApp({super.key});

  @override
  ConsumerState<MonatizaApp> createState() => _MonatizaAppState();
}

class _MonatizaAppState extends ConsumerState<MonatizaApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Sync starts only once the database key is resolved (never in the
    // locked/error state); see the `ref.listen` in [build].
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Brings the local sync server and mDNS advertisement up and runs the
  /// opening auto-sync. Called once the database key has resolved. Both are
  /// fire-and-forget: a no-op when not paired, and the runner skips when busy
  /// or without network, so nothing thrown here reaches the UI.
  void _startSync() {
    unawaited(ref.read(syncPresenceProvider).start());
    unawaited(ref.read(syncRunnerProvider).runAuto());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    // Don't touch sync while the data is locked or still opening.
    if (!ref.read(databaseKeyProvider).hasValue) return;
    final presence = ref.read(syncPresenceProvider);
    switch (state) {
      case AppLifecycleState.resumed:
        // Back in the foreground: (re-)advertise, in case the wifi/IP changed
        // while away.
        unawaited(presence.start());
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        // Leaving the foreground for real: release the socket and stop
        // announcing. Not on `inactive`/`hidden` (notification shade, a
        // permission dialog) — those must not take us off the air.
        unawaited(presence.stop());
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    // Start sync once, the first time the database key resolves successfully.
    ref.listen<AsyncValue<String>>(databaseKeyProvider, (prev, next) {
      final wasReady = prev?.hasValue ?? false;
      if (next.hasValue && !wasReady) {
        _startSync();
      }
    });

    final keyState = ref.watch(databaseKeyProvider);

    return keyState.when(
      // Data is open: the real app, behind the app lock.
      data: (_) => _appShell(
        home: null,
        router: ref.watch(goRouterProvider),
        lock: true,
      ),
      // Resolving the key: a plain themed splash (no app lock, no router yet).
      loading: () =>
          _appShell(home: const _StartupSplash(), router: null, lock: false),
      // Key gone/unreadable while data exists: reassure and offer retry.
      error: (_, _) => _appShell(
        home: DatabaseLockedScreen(
          onRetry: () => ref.invalidate(databaseKeyProvider),
        ),
        router: null,
        lock: false,
      ),
    );
  }

  /// Builds the [MaterialApp] with the shared localization and theme. When
  /// [router] is given it uses `MaterialApp.router`; otherwise it shows [home].
  /// [lock] wraps the content in the app lock (only for the real app).
  Widget _appShell({
    required Widget? home,
    required GoRouter? router,
    required bool lock,
  }) {
    const locale = Locale('pt', 'BR');
    const supportedLocales = <Locale>[Locale('pt', 'BR'), Locale('pt')];
    const delegates = <LocalizationsDelegate<dynamic>>[
      AppLocalizations.delegate,
      FLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ];
    Widget builder(BuildContext context, Widget? child) => FTheme(
          data: AppTheme.themeFor(MediaQuery.platformBrightnessOf(context)),
          child: lock ? AppLockGate(child: child!) : child!,
        );

    if (router != null) {
      return MaterialApp.router(
        debugShowCheckedModeBanner: false,
        onGenerateTitle: (context) => AppLocalizations.of(context)!.appTitle,
        routerConfig: router,
        locale: locale,
        supportedLocales: supportedLocales,
        localizationsDelegates: delegates,
        theme: ThemeData(brightness: Brightness.light),
        darkTheme: ThemeData(brightness: Brightness.dark),
        themeMode: ThemeMode.system,
        builder: builder,
      );
    }
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      onGenerateTitle: (context) => AppLocalizations.of(context)!.appTitle,
      home: home,
      locale: locale,
      supportedLocales: supportedLocales,
      localizationsDelegates: delegates,
      theme: ThemeData(brightness: Brightness.light),
      darkTheme: ThemeData(brightness: Brightness.dark),
      themeMode: ThemeMode.system,
      builder: builder,
    );
  }
}

/// Minimal themed splash shown while the database key is being resolved.
class _StartupSplash extends StatelessWidget {
  const _StartupSplash();

  @override
  Widget build(BuildContext context) {
    return const FScaffold(
      child: Center(child: CircularProgressIndicator()),
    );
  }
}
