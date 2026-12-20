import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/app/app.dart';
import 'package:monatiza/app/firebase_bootstrap.dart';
import 'package:monatiza/modules/ai/ai.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase/App Check (RF-04). If it fails, the app still runs in
  // no-AI mode (D-50).
  final firebaseReady = await bootstrapFirebase();

  // ProviderScope enables Riverpod for the whole app (dependency injection,
  // decision P-05 in doc/memory.md).
  runApp(
    ProviderScope(
      overrides: [firebaseReadyProvider.overrideWithValue(firebaseReady)],
      child: const MonatizaApp(),
    ),
  );
}
