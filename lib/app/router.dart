import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:monatiza/app/home_screen.dart';
import 'package:monatiza/app/scaffold_with_nav_bar.dart';
import 'package:monatiza/modules/categories/categories.dart';
import 'package:monatiza/modules/manual_expenses/manual_expenses.dart';
import 'package:monatiza/modules/receipts/receipts.dart';
import 'package:monatiza/modules/reports/reports.dart';
import 'package:monatiza/modules/settings/settings.dart';
import 'package:monatiza/modules/sync/sync.dart';

/// Application router.
///
/// Dependency injection is done through Riverpod providers (decision P-05,
/// doc/memory.md). Modules will expose their routes and register them here as
/// they are built in later tasks.
final goRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    routes: <RouteBase>[
      // The three primary views live in a stateful shell with a bottom
      // navigation bar (T-20). Each branch keeps its own navigation state.
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            ScaffoldWithNavBar(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/relatorios',
                builder: (context, state) => const ReportsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/configuracao',
                builder: (context, state) => const ConfigScreen(),
              ),
            ],
          ),
        ],
      ),
      // Screens pushed over the shell: they cover the bottom bar, so it is not
      // shown on any of them.
      GoRoute(
        path: '/novo-gasto',
        builder: (context, state) => const NewExpenseScreen(),
      ),
      GoRoute(
        path: '/escanear-ticket',
        builder: (context, state) => const QrScannerScreen(),
      ),
      // Scans a QR and returns its raw value (no SEFAZ fetch), to correct an
      // access key from the review screen (T-28).
      GoRoute(
        path: '/escanear-chave',
        builder: (context, state) => const QrKeyScannerScreen(),
      ),
      GoRoute(
        path: '/foto-ticket',
        builder: (context, state) => const PhotoReceiptScreen(),
      ),
      GoRoute(
        path: '/revisar-ticket',
        builder: (context, state) =>
            ReceiptReviewScreen(args: state.extra! as ReceiptReviewArgs),
      ),
      GoRoute(
        path: '/vincular-celular',
        builder: (context, state) => const PairDeviceScreen(),
        routes: [
          GoRoute(
            path: 'escanear',
            builder: (context, state) => const PairScanScreen(),
          ),
        ],
      ),
      GoRoute(
        path: '/sincronizar-teste',
        builder: (context, state) => const SyncTestScreen(),
      ),
      GoRoute(
        path: '/sincronizar-diagnostico',
        builder: (context, state) => const SyncDiagnosticsScreen(),
      ),
      GoRoute(
        path: '/exportar-backup',
        builder: (context, state) => const BackupScreen(),
      ),
      GoRoute(
        path: '/categorias',
        builder: (context, state) => const CategoryManagementScreen(),
      ),
      GoRoute(
        path: '/regras',
        builder: (context, state) => const CategoryRulesScreen(),
      ),
    ],
  );
});
