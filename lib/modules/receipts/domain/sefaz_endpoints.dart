import 'package:monatiza/modules/receipts/domain/receipt_exceptions.dart';

/// One official SEFAZ NFC-e consultation endpoint for a state (UF).
///
/// Kept separate from the HTML parser so new states can be added without
/// touching parsing logic (RF-01, D-74). Today only São Paulo (SP) is wired up;
/// other states are a future task — do NOT add a UF here without its official
/// host(s) and a real receipt to test against.
class SefazEndpoint {
  const SefazEndpoint({
    required this.uf,
    required this.hosts,
    required this.consultationPath,
    this.shortPaths = const <String>{},
  });

  /// State code, e.g. `SP`.
  final String uf;

  /// Official hosts for this state, lowercase.
  final Set<String> hosts;

  /// Path of the full public consultation page (the one the parser expects).
  final String consultationPath;

  /// Short redirect paths (e.g. `/qrcode`) that must be rewritten to
  /// [consultationPath] before fetching. The short path 302-redirects to the
  /// full page, but that extra hop sits behind an anti-bot WAF that `dart:io`
  /// cannot follow (it resets the connection), so we rewrite it locally (T-27).
  final Set<String> shortPaths;
}

/// Registry and resolver for the URLs encoded in NFC-e QR codes.
class SefazEndpoints {
  const SefazEndpoints._();

  /// São Paulo. `https://www.nfce.fazenda.sp.gov.br/qrcode?p=…` 302-redirects to
  /// [consultationPath] keeping `p` unchanged; we rewrite it locally (T-27).
  static const SefazEndpoint sp = SefazEndpoint(
    uf: 'SP',
    hosts: <String>{'www.nfce.fazenda.sp.gov.br'},
    consultationPath: '/NFCeConsultaPublica/Paginas/ConsultaQRCode.aspx',
    shortPaths: <String>{'/qrcode'},
  );

  /// Every supported state.
  static const List<SefazEndpoint> all = <SefazEndpoint>[sp];

  /// Normalizes [rawQr] into the URL that should actually be fetched, without
  /// doing any I/O:
  ///
  ///  - a non-URL, or one without a host, raises [InvalidQrException];
  ///  - a host that belongs to no supported state raises
  ///    [UnsupportedStateException] (carries the host for a precise message);
  ///  - `http` is upgraded to `https`;
  ///  - a known short path (e.g. `/qrcode`) is rewritten to the state's full
  ///    consultation path.
  ///
  /// The query string — which carries `p` (access key, signature, CSC id) — is
  /// never altered.
  static Uri resolve(String rawQr) {
    final trimmed = rawQr.trim();
    if (trimmed.isEmpty) {
      throw const InvalidQrException('Empty QR code.');
    }

    final Uri uri;
    try {
      uri = Uri.parse(trimmed);
    } on FormatException {
      throw const InvalidQrException('QR is not a valid URL.');
    }
    if (!uri.hasScheme || uri.host.isEmpty) {
      throw const InvalidQrException('QR is not a valid URL.');
    }

    final host = uri.host.toLowerCase();
    final endpoint = _forHost(host);
    if (endpoint == null) {
      throw UnsupportedStateException(host);
    }

    // Upgrade http → https; never touch the query (`p`).
    var normalized =
        uri.scheme == 'https' ? uri : uri.replace(scheme: 'https');

    // Rewrite a known short redirect path to the full consultation page.
    if (endpoint.shortPaths.any((p) => _samePath(normalized.path, p))) {
      normalized = normalized.replace(path: endpoint.consultationPath);
    }
    return normalized;
  }

  static SefazEndpoint? _forHost(String host) {
    for (final endpoint in all) {
      if (endpoint.hosts.contains(host)) return endpoint;
    }
    return null;
  }

  /// Compares two paths case-insensitively, ignoring a trailing slash.
  static bool _samePath(String a, String b) {
    String strip(String s) =>
        s.replaceAll(RegExp(r'/+$'), '').toLowerCase();
    return strip(a) == strip(b);
  }
}
