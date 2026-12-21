import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:monatiza/app/home_placeholder_screen.dart';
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
      GoRoute(
        path: '/',
        builder: (context, state) => const HomePlaceholderScreen(),
      ),
      GoRoute(
        path: '/novo-gasto',
        builder: (context, state) => const NewExpenseScreen(),
      ),
      GoRoute(
        path: '/escanear-ticket',
        builder: (context, state) => const QrScannerScreen(),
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
        path: '/relatorios',
        builder: (context, state) => const ReportsScreen(),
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
        path: '/exportar-backup',
        builder: (context, state) => const BackupScreen(),
      ),
      GoRoute(
        path: '/configuracao',
        builder: (context, state) => const ConfigScreen(),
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
