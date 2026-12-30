import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/app/app.dart';
import 'package:monatiza/core/database/database_providers.dart';
import 'package:monatiza/modules/app_lock/app_lock.dart';
import 'package:monatiza/modules/reports/reports.dart';

import '../support/fake_authenticator.dart';

/// Boots the real app kept locked (the fake authenticator never unlocks).
Widget _lockedApp() => ProviderScope(
      overrides: [
        authenticatorProvider
            .overrideWithValue(FakeAuthenticator(unlocks: false)),
        // Resolve the startup key gate so the app reaches the (locked) home.
        databaseKeyProvider.overrideWith((ref) async => '0' * 64),
        // The home (behind the lock) reads the month total from a drift stream;
        // stub it so the test does not open the real (encrypted) database.
        categoryTotalsProvider
            .overrideWith((ref, range) => const Stream<List<CategoryTotal>>.empty()),
      ],
      child: const MonatizaApp(),
    );

// The lock screen shows the "Desbloquear" button; used as its stable marker.
final _lockButton = find.text('Desbloquear');

void main() {
  testWidgets('while locked, the bottom bar is hidden, untappable and back '
      'does not reveal the content', (tester) async {
    await tester.pumpWidget(_lockedApp());
    await tester.pumpAndSettle();

    // The lock screen is shown over everything.
    expect(_lockButton, findsOneWidget);

    // The bottom bar exists behind the lock, but the lock's full-screen scaffold
    // sits on top (last child of the gate's Stack) and covers the bar's area,
    // so the bar is not visible.
    final bar = find.byType(FBottomNavigationBar);
    expect(bar, findsOneWidget);
    final lockScaffold =
        find.ancestor(of: _lockButton, matching: find.byType(FScaffold));
    final lockRect = tester.getRect(lockScaffold);
    final barRect = tester.getRect(bar);
    expect(lockRect.top, lessThanOrEqualTo(barRect.top));
    expect(lockRect.bottom, greaterThanOrEqualTo(barRect.bottom));
    expect(lockRect.left, lessThanOrEqualTo(barRect.left));
    expect(lockRect.right, greaterThanOrEqualTo(barRect.right));

    // Tapping where the "Relatórios" destination sits is absorbed by the lock:
    // it does not navigate (Reports view never appears) and stays locked.
    await tester.tap(find.text('Relatórios'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byType(ReportsScreen), findsNothing);
    expect(_lockButton, findsOneWidget);

    // The Android back button does not reveal the content: the lock stays up.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_lockButton, findsOneWidget);
  });
}
