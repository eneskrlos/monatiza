import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/app/router.dart';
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
    // Stay reachable for sync while the app is foregrounded and paired: bring
    // the local server and mDNS advertisement up (a no-op when not paired).
    // This is the fix behind T-26/D-76 — the peer's server used to be down when
    // the other phone connected.
    unawaited(ref.read(syncPresenceProvider).start());
    // Automatic background sync on app open (RF-10.6, T-17). Fire-and-forget so
    // it never blocks the UI; the runner itself skips when busy or without
    // network and logs any error, so nothing can be thrown here.
    unawaited(ref.read(syncRunnerProvider).runAuto());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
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
    final router = ref.watch(goRouterProvider);

    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      onGenerateTitle: (context) => AppLocalizations.of(context)!.appTitle,
      routerConfig: router,
      locale: const Locale('pt', 'BR'),
      supportedLocales: const <Locale>[Locale('pt', 'BR'), Locale('pt')],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        AppLocalizations.delegate,
        FLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      theme: ThemeData(brightness: Brightness.light),
      darkTheme: ThemeData(brightness: Brightness.dark),
      themeMode: ThemeMode.system,
      builder: (context, child) => FTheme(
        data: AppTheme.themeFor(MediaQuery.platformBrightnessOf(context)),
        child: AppLockGate(child: child!),
      ),
    );
  }
}
