import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/core/identity/identity_providers.dart';
import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/modules/ai/ai.dart'
    show AiAvailability, AiMode, AiQuota, aiAvailabilityProvider;
import 'package:monatiza/modules/settings/presentation/config_screen.dart';
import 'package:monatiza/modules/sync/sync.dart'
    show SyncPeerInfo, syncPeersProvider;

const _quota = AiQuota(used: 3);

Widget _harness({
  String name = 'Ernes',
  List<SyncPeerInfo> peers = const [],
  AiAvailability availability =
      const AiAvailability(mode: AiMode.enabled, quota: _quota),
}) {
  return ProviderScope(
    overrides: [
      currentUserNameProvider.overrideWith((ref) async => name),
      aiAvailabilityProvider.overrideWith((ref) async => availability),
      syncPeersProvider.overrideWith((ref) async => peers),
    ],
    child: MaterialApp(
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR'), Locale('pt')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        FLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      builder: (context, child) => FTheme(
        data: FTheme.neutral.light.touch,
        child: child!,
      ),
      home: const ConfigScreen(),
    ),
  );
}

void main() {
  testWidgets('shows the device name, quota and section links', (tester) async {
    await tester.pumpWidget(_harness());
    await tester.pump(); // resolve the overridden futures

    final l10n = await AppLocalizations.delegate.load(const Locale('pt'));
    expect(find.text('Ernes'), findsOneWidget);
    expect(find.text(l10n.aiQuotaLabel(_quota.used, _quota.limit)), findsOneWidget);
    expect(find.text(l10n.pairButton), findsOneWidget);

    // The data-section links sit at the bottom of a lazy ListView, so scroll
    // each into view before asserting it renders.
    final scrollable = find.byType(Scrollable).first;
    for (final label in [l10n.categoriesTitle, l10n.rulesTitle, l10n.backupButton]) {
      await tester.scrollUntilVisible(find.text(label), 200, scrollable: scrollable);
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets('shows the empty message when there are no linked phones',
      (tester) async {
    await tester.pumpWidget(_harness());
    await tester.pump();

    final l10n = await AppLocalizations.delegate.load(const Locale('pt'));
    expect(find.text(l10n.configNoPeers), findsOneWidget);
  });

  testWidgets('lists a linked phone with its name and a rename button',
      (tester) async {
    await tester.pumpWidget(
      _harness(peers: const [(deviceId: 'peer-1', name: 'Celular da Ana')]),
    );
    await tester.pump();

    final l10n = await AppLocalizations.delegate.load(const Locale('pt'));
    expect(find.text('Celular da Ana'), findsOneWidget);
    expect(find.text(l10n.configRename), findsOneWidget);
    expect(find.text(l10n.configNoPeers), findsNothing);
  });
}
