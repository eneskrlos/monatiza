import 'package:uuid/uuid.dart';

/// Generates the UUIDs used as primary keys for every row (doc/plan.md section
/// 5). IDs are random (UUID v4) and generated on the device — never
/// autoincrement.
const Uuid _uuid = Uuid();

/// Returns a new random UUID (v4) as a string.
String generateUuid() => _uuid.v4();
