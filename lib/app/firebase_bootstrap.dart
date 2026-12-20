import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';

import 'package:monatiza/firebase_options.dart';

/// Initializes Firebase and App Check with the debug provider (RF-04.3, D-21).
///
/// Returns true when ready. On any failure (missing/invalid config, App Check),
/// it returns false and the app runs in no-AI mode (D-50) instead of crashing.
/// It never throws. The App Check debug token is printed to logcat at runtime
/// and must be registered in the Firebase console (never committed).
Future<bool> bootstrapFirebase() async {
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    await FirebaseAppCheck.instance.activate(
      providerAndroid: const AndroidDebugProvider(),
    );
    return true;
  } on Object {
    return false;
  }
}
