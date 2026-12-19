import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/app/app.dart';

void main() {
  // ProviderScope enables Riverpod for the whole app (dependency injection,
  // decision P-05 in doc/memory.md).
  runApp(const ProviderScope(child: MonatizaApp()));
}
