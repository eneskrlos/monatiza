import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/core/identity/identity_providers.dart';
import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/core/ui/theme.dart';
import 'package:monatiza/modules/ai/ai.dart'
    show
        AiAvailability,
        AiManualSwitch,
        AiMode,
        AiQuota,
        aiAvailabilityProvider,
        aiManualSwitchProvider;
import 'package:monatiza/modules/settings/presentation/config_screen.dart';
import 'package:monatiza/modules/sync/sync.dart'
    show SyncPeerInfo, isPairedProvider, syncPeersProvider;

/// A peer that has already synced (so its rename row is shown).
SyncPeerInfo _syncedPeer(String name) =>
    (deviceId: 'peer-1', name: name, lastSyncAt: '2026-12-29T10:30:00');

const _quota = AiQuota(used: 3);
const _enabled = AiAvailability(mode: AiMode.enabled, quota: _quota);
const _noAi = AiAvailability(mode: AiMode.manualOff, quota: _quota);

/// A manual AI switch that keeps its value in memory, to check the UI stores
/// the flag through the real provider path.
class _StoringSwitch implements AiManualSwitch {
  _StoringSwitch(this.value);
  bool value;
  @override
  Future<bool> isNoAiForced() async => value;
  @override
  Future<void> setNoAiForced(bool v) async => value = v;
}

Widget _localized(Widget home, {bool dark = false}) => MaterialApp(
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR'), Locale('pt')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        FLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      builder: (context, child) => FTheme(
        data: dark ? AppTheme.dark : AppTheme.light,
        child: child!,
      ),
      home: home,
    );

Widget _harness({
  String name = 'Ernesto',
  List<SyncPeerInfo> peers = const [],
  bool isPaired = false,
  AiAvailability availability = _enabled,
  AiManualSwitch? manualSwitch,
  bool dark = false,
  double textScale = 1.0,
  Size size = const Size(400, 900),
}) {
  return ProviderScope(
    overrides: [
      currentUserNameProvider.overrideWith((ref) async => name),
      aiAvailabilityProvider.overrideWith((ref) async => availability),
      syncPeersProvider.overrideWith((ref) => Stream.value(peers)),
      isPairedProvider.overrideWith((ref) async => isPaired),
      if (manualSwitch != null)
        aiManualSwitchProvider.overrideWithValue(manualSwitch),
    ],
    child: _localized(
      MediaQuery(
        data: MediaQueryData(
          size: size,
          textScaler: TextScaler.linear(textScale),
        ),
        child: const ConfigScreen(),
      ),
      dark: dark,
    ),
  );
}

/// A router harness: ConfigScreen at '/', plus a marker page at every route the
/// rows can open, so navigation can be asserted.
const _routes = {
  '/vincular-celular',
  '/sincronizar-teste',
  '/categorias',
  '/regras',
  '/exportar-backup',
};

Widget _routerHarness() {
  final router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(path: '/', builder: (_, _) => const ConfigScreen()),
      for (final r in _routes)
        GoRoute(path: r, builder: (_, _) => Text('DEST $r')),
    ],
  );
  return ProviderScope(
    overrides: [
      currentUserNameProvider.overrideWith((ref) async => 'Ernesto'),
      aiAvailabilityProvider.overrideWith((ref) async => _enabled),
      syncPeersProvider.overrideWith((ref) => Stream.value(const [])),
      isPairedProvider.overrideWith((ref) async => false),
    ],
    child: MaterialApp.router(
      routerConfig: router,
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR'), Locale('pt')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        FLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      builder: (context, child) => FTheme(data: AppTheme.light, child: child!),
    ),
  );
}

Future<AppLocalizations> _l10n() =>
    AppLocalizations.delegate.load(const Locale('pt'));

void main() {
  testWidgets('shows the four groups and all their rows', (tester) async {
    await tester.pumpWidget(_harness(
      peers: [_syncedPeer('Celular da Ana')],
      isPaired: true,
    ));
    await tester.pump(); // resolve the overridden futures

    final l10n = await _l10n();
    final scrollable = find.byType(Scrollable).first;

    // The four section titles and every row label, scrolled into view in order.
    for (final label in [
      l10n.configDeviceSection, // group 1
      'Ernesto',
      l10n.configAiSection, // group 2
      l10n.aiQuotaLabel(_quota.used, _quota.limit),
      l10n.aiModeSwitchLabel,
      l10n.configDevicesSection, // group 3
      'Celular da Ana',
      l10n.pairButton,
      l10n.syncButton,
      l10n.configDataSection, // group 4
      l10n.categoriesTitle,
      l10n.rulesTitle,
      l10n.backupButton,
    ]) {
      await tester.scrollUntilVisible(find.text(label), 100,
          scrollable: scrollable);
      expect(find.text(label), findsOneWidget, reason: 'missing row: $label');
    }
  });

  testWidgets('shows the empty message when there are no linked phones',
      (tester) async {
    await tester.pumpWidget(_harness());
    await tester.pump();

    final l10n = await _l10n();
    expect(find.text(l10n.configNoPeers), findsOneWidget);
  });

  testWidgets('lists a linked phone with its name and a rename action',
      (tester) async {
    await tester.pumpWidget(
      _harness(peers: [_syncedPeer('Celular da Ana')], isPaired: true),
    );
    await tester.pump();

    final l10n = await _l10n();
    expect(find.text('Celular da Ana'), findsOneWidget);
    expect(find.text(l10n.configRename), findsOneWidget);
    expect(find.text(l10n.configNoPeers), findsNothing);
  });

  testWidgets('paired but no peer yet shows "waiting for the other phone"',
      (tester) async {
    await tester.pumpWidget(_harness(isPaired: true));
    await tester.pump();

    final l10n = await _l10n();
    expect(find.text(l10n.configPairingWaiting), findsOneWidget);
    expect(find.text(l10n.configNoPeers), findsNothing);
  });

  testWidgets('a scanned-but-unsynced peer shows "linked, not synced yet"',
      (tester) async {
    await tester.pumpWidget(_harness(
      peers: const [(deviceId: 'peer-1', name: 'peer-1', lastSyncAt: null)],
      isPaired: true,
    ));
    await tester.pump();

    final l10n = await _l10n();
    expect(find.text(l10n.configPairingLinkedNotSynced), findsOneWidget);
    // No rename row before the first sync.
    expect(find.text(l10n.configRename), findsNothing);
  });

  testWidgets('each navigation row opens its screen', (tester) async {
    final l10n = await _l10n();
    final cases = <String, String>{
      l10n.pairButton: '/vincular-celular',
      l10n.syncButton: '/sincronizar-teste',
      l10n.categoriesTitle: '/categorias',
      l10n.rulesTitle: '/regras',
      l10n.backupButton: '/exportar-backup',
    };

    for (final entry in cases.entries) {
      await tester.pumpWidget(_routerHarness());
      await tester.pump(); // resolve futures
      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(find.text(entry.key), 100,
          scrollable: scrollable);
      await tester.ensureVisible(find.text(entry.key));
      await tester.pump();
      await tester.tap(find.text(entry.key));
      await tester.pumpAndSettle();
      expect(find.text('DEST ${entry.value}'), findsOneWidget,
          reason: 'row ${entry.key} did not open ${entry.value}');
    }
  });

  testWidgets('Editar opens the device-name dialog', (tester) async {
    await tester.pumpWidget(_harness());
    await tester.pump();

    final l10n = await _l10n();
    await tester.tap(find.text(l10n.configEdit));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text(l10n.commonSave), findsOneWidget);

    // Close the dialog so no cursor timer outlives the test.
    await tester.tap(find.text(l10n.commonCancel));
    await tester.pumpAndSettle();
  });

  testWidgets('Modo sem IA stores the flag when toggled', (tester) async {
    final sw = _StoringSwitch(false);
    await tester.pumpWidget(_harness(manualSwitch: sw, availability: _enabled));
    await tester.pump();

    // Off at first.
    expect(tester.widget<FSwitch>(find.byType(FSwitch)).value, isFalse);

    await tester.tap(find.byType(FSwitch));
    await tester.pump();
    expect(sw.value, isTrue); // the new value was written through the provider
  });

  testWidgets('on restart with the flag set, Modo sem IA shows on',
      (tester) async {
    // Availability built from the persisted "no AI" value (app reopened).
    await tester.pumpWidget(_harness(availability: _noAi));
    await tester.pump();

    expect(tester.widget<FSwitch>(find.byType(FSwitch)).value, isTrue);
  });

  testWidgets('nothing overflows at 360 width with 130% text (light)',
      (tester) async {
    await tester.pumpWidget(_harness(
      peers: [_syncedPeer('Celular da família toda')],
      isPaired: true,
      size: const Size(360, 900),
      textScale: 1.3,
    ));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('nothing overflows at 360 width with 130% text (dark)',
      (tester) async {
    await tester.pumpWidget(_harness(
      peers: [_syncedPeer('Celular da família toda')],
      isPaired: true,
      size: const Size(360, 900),
      textScale: 1.3,
      dark: true,
    ));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('the last row is not hidden behind the bottom bar',
      (tester) async {
    const barHeight = 80.0;
    const screen = Size(360, 780);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUserNameProvider.overrideWith((ref) async => 'Ernesto'),
          aiAvailabilityProvider.overrideWith((ref) async => _enabled),
          syncPeersProvider.overrideWith((ref) => Stream.value(const [])),
          isPairedProvider.overrideWith((ref) async => false),
        ],
        child: _localized(
          MediaQuery(
            data: const MediaQueryData(size: screen),
            child: const Column(
              children: [
                // The config view fills the space above a fixed bottom bar,
                // exactly as the shell scaffold composes them.
                Expanded(child: ConfigScreen()),
                SizedBox(
                  height: barHeight,
                  child: ColoredBox(color: Color(0xFF000000)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final l10n = await _l10n();
    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.text(l10n.backupButton), 100,
        scrollable: scrollable);

    // The last row sits fully above the bottom bar.
    final rowBottom = tester.getRect(find.text(l10n.backupButton)).bottom;
    expect(rowBottom, lessThanOrEqualTo(screen.height - barHeight));
  });
}
