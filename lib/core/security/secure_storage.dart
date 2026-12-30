import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Shared secure-storage instance for the whole app.
///
/// `resetOnError: false` is deliberate and important. By default
/// `flutter_secure_storage` (`resetOnError: true`) **permanently erases every
/// stored value** when it hits a read/decrypt error. We must never silently
/// lose the database encryption key, the device id or the pairing secret: a
/// transient error has to throw and be handled, not wipe the data. See D-80.
///
/// Only `resetOnError` is overridden; the cipher algorithms and storage
/// namespace keep their defaults, so existing installs keep reading the same
/// entries after an app update (the update must not change the key or data).
const FlutterSecureStorage appSecureStorage = FlutterSecureStorage(
  aOptions: AndroidOptions(resetOnError: false),
);
