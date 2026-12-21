import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/modules/settings/domain/backup_exporter.dart';
import 'package:monatiza/modules/settings/data/backup_sharer.dart';
import 'package:monatiza/modules/settings/presentation/backup_providers.dart';
import 'package:monatiza/modules/settings/presentation/backup_screen.dart';

class _FakeExporter implements BackupExporter {
  int calls = 0;
  @override
  Future<BackupFile> export() async {
    calls++;
    return BackupFile(file: File('/tmp/x.db'), fileName: 'x.db');
  }
}

class _FakeSharer implements BackupSharer {
  BackupFile? shared;
  @override
  Future<void> share(BackupFile backup) async => shared = backup;
}

Widget _harness(BackupExporter exporter, BackupSharer sharer) {
  return ProviderScope(
    overrides: [
      backupExporterProvider.overrideWithValue(exporter),
      backupSharerProvider.overrideWithValue(sharer),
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
      home: const BackupScreen(),
    ),
  );
}

void main() {
  testWidgets('shows the key warning and the export button', (tester) async {
    await tester.pumpWidget(_harness(_FakeExporter(), _FakeSharer()));

    final l10n = await AppLocalizations.delegate.load(const Locale('pt'));
    expect(find.text(l10n.backupKeyWarning), findsOneWidget);
    expect(find.text(l10n.backupButton), findsOneWidget);
  });

  testWidgets('exporting shares the file and reports success', (tester) async {
    final exporter = _FakeExporter();
    final sharer = _FakeSharer();
    await tester.pumpWidget(_harness(exporter, sharer));

    final l10n = await AppLocalizations.delegate.load(const Locale('pt'));
    await tester.tap(find.text(l10n.backupButton));
    await tester.pump(); // start the async work
    await tester.pump(const Duration(milliseconds: 300)); // settle futures + tap timer

    expect(exporter.calls, 1);
    expect(sharer.shared?.fileName, 'x.db');
    expect(find.text(l10n.backupDone), findsOneWidget);
  });
}
