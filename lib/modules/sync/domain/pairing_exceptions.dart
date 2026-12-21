/// Raised when a scanned pairing QR cannot be understood (wrong app, damaged
/// code, or an unsupported protocol version). The user is told to try again;
/// the raw content is never logged (it carries a secret).
class PairingFormatException implements Exception {
  const PairingFormatException(this.reason);

  final String reason;

  @override
  String toString() => 'PairingFormatException: $reason';
}
