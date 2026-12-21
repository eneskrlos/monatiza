import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/modules/sync/data/pairing_codec.dart';
import 'package:monatiza/modules/sync/domain/pairing.dart';
import 'package:monatiza/modules/sync/presentation/pair_device_screen.dart';
import 'package:monatiza/modules/sync/presentation/pairing_providers.dart';
import 'package:monatiza/modules/sync/presentation/pairing_qr_view.dart';

Widget _harness({required String qrData, required bool paired}) {
  return ProviderScope(
    overrides: [
      pairingQrDataProvider.overrideWith((ref) async => qrData),
      isPairedProvider.overrideWith((ref) async => paired),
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
      home: const PairDeviceScreen(),
    ),
  );
}

void main() {
  final qrData = const PairingCodec().encode(
    PairingPayload(
      deviceId: 'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee',
      secret: Uint8List.fromList(List<int>.generate(32, (i) => i)),
    ),
  );

  testWidgets('shows the pairing QR and the scan button', (tester) async {
    await tester.pumpWidget(_harness(qrData: qrData, paired: false));
    await tester.pump(); // resolve the futures

    final l10n = await AppLocalizations.delegate.load(const Locale('pt'));
    expect(find.byType(PairingQrView), findsOneWidget);
    expect(find.text(l10n.pairScanButton), findsOneWidget);
    expect(find.text(l10n.pairInstructions), findsOneWidget);
  });

  testWidgets('shows the re-pair notice when already paired', (tester) async {
    await tester.pumpWidget(_harness(qrData: qrData, paired: true));
    await tester.pump();

    final l10n = await AppLocalizations.delegate.load(const Locale('pt'));
    expect(find.text(l10n.pairAlreadyPaired), findsOneWidget);
  });
}
