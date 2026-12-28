// TEMP T-27 (diagnóstico): instrumenta el pipeline del lector de QR
// (URL → descarga → parseo) SIN cambiar la lógica real, para ubicar en qué
// etapa falla la lectura de tiendas distintas del Shibata.
//
// Privacidad (requisitos de Ernes): NO guarda nada, NO escribe en logs, y NO
// muestra comercio, productos, clave de acceso, CPF ni la URL completa — solo
// host y ruta. Los valores que fallan se muestran **enmascarados**: cada
// dígito como 9 y cada letra como A, conservando signos, espacios y puntuación.
//
// Eliminar este archivo (y el botón "Diagnóstico do QR" de la pantalla del
// escáner) al cerrar T-27, junto con la lógica de corrección.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data' show BytesBuilder;

import 'package:html/dom.dart';
import 'package:html/parser.dart' as html_parser;

import 'package:monatiza/core/money/money.dart';

class QrDiagnostic {
  const QrDiagnostic();

  /// Hosts oficiales de SP (solo informativo en el diagnóstico; la validación
  /// real llega en la Fase 2).
  static const Set<String> _officialHostsSp = {'www.nfce.fazenda.sp.gov.br'};
  static const Duration _timeout = Duration(seconds: 20);
  static const String _userAgent = 'Monatiza/1.0';

  /// Corre el diagnóstico sobre el valor crudo del QR y devuelve un informe de
  /// texto listo para copiar. Nunca lanza: todo error se reporta en el informe.
  Future<String> run(String rawQr) async {
    final out = StringBuffer();
    out.writeln('DIAGNÓSTICO QR (T-27)');
    out.writeln('valores mascarados: 9=dígito, A=letra; signos/espacios iguais');
    out.writeln('——');

    // ───── ETAPA B: URL ─────
    final Uri? uri = _tryParse(rawQr.trim());
    out.writeln('[B] URL');
    if (uri == null) {
      out.writeln('  URL inválida (não é um URI).');
      out.writeln('——\nFim: parou em B (URL inválida).');
      return out.toString();
    }
    final scheme = uri.scheme.isEmpty ? '(sem)' : uri.scheme;
    final host = uri.host.isEmpty ? '(sem)' : uri.host;
    out.writeln('  esquema: $scheme');
    out.writeln('  host: $host');
    out.writeln('  rota: ${uri.path}');
    out.writeln('  host oficial SP: '
        '${_officialHostsSp.contains(host.toLowerCase()) ? 'sim' : 'não'}');
    final p = uri.queryParameters['p'];
    if (p == null) {
      out.writeln('  parâmetro "p": ausente');
    } else {
      final fields = p.split('|'); // queryParameters já decodifica %7C
      out.writeln('  "p": ${fields.length} campos '
          '(versão=${fields.length >= 2 ? fields[1] : '?'})');
    }
    out.writeln('——');

    // ───── ETAPA C: descarga ─────
    out.writeln('[C] Descarga');
    final _FetchOutcome fetch = await _fetch(uri);
    out.writeln('  código HTTP: ${fetch.statusCode ?? '(sem)'}');
    out.writeln('  redireções: ${fetch.redirects}');
    out.writeln('  host final: ${fetch.finalHost ?? '(sem)'}');
    out.writeln('  host final oficial SP: '
        '${fetch.finalHost != null && _officialHostsSp.contains(fetch.finalHost!.toLowerCase()) ? 'sim' : 'não'}');
    out.writeln('  Content-Type: ${fetch.mimeType ?? '(sem)'}');
    out.writeln('  charset do cabeçalho: ${fetch.headerCharset ?? '(sem)'}');
    out.writeln('  tamanho: ${fetch.byteLength} bytes');
    out.writeln('  UTF-8 estrito: ${fetch.utf8Strict == null ? 'n/d' : (fetch.utf8Strict! ? 'ok' : 'falhou')}');
    out.writeln('  decodificado como: ${fetch.decodedAs ?? '(nenhum)'}');
    if (fetch.exceptionType != null) {
      out.writeln('  EXCEÇÃO: ${fetch.exceptionType}');
      out.writeln('——\nFim: parou em C (descarga).');
      return out.toString();
    }
    if (fetch.html == null) {
      out.writeln('  sem corpo legível.');
      out.writeln('——\nFim: parou em C (sem corpo).');
      return out.toString();
    }
    out.writeln('——');

    // ───── ETAPA D: parseo ─────
    out.writeln('[D] Parseo');
    _diagnoseParse(fetch.html!, out);
    out.writeln('——\nFim.');
    return out.toString();
  }

  Uri? _tryParse(String s) {
    if (s.isEmpty) return null;
    try {
      return Uri.parse(s);
    } on FormatException {
      return null;
    }
  }

  /// Descarga instrumentada que **imita al cliente real**: deja que
  /// `HttpClient` siga las redirecciones solo (`followRedirects` por defecto),
  /// con el mismo User-Agent y timeout. Después lee `response.redirects` para
  /// contar los saltos y hallar el host final, el Content-Type/charset, el
  /// tamaño y si UTF-8 estricto funciona. Así el diagnóstico refleja lo que
  /// hace de verdad el lector, en vez de un bucle de redirecciones propio.
  Future<_FetchOutcome> _fetch(Uri start) async {
    final result = _FetchOutcome();
    final client = HttpClient()..connectionTimeout = _timeout;
    try {
      final request = await client.getUrl(start);
      request.headers.set(HttpHeaders.userAgentHeader, _userAgent);
      final response = await request.close().timeout(_timeout);

      result.statusCode = response.statusCode;
      result.redirects = response.redirects.length;
      var current = start;
      for (final r in response.redirects) {
        current = current.resolveUri(r.location);
      }
      result.finalHost = current.host;
      result.mimeType = response.headers.contentType?.mimeType;
      result.headerCharset = response.headers.contentType?.charset;

      final builder = BytesBuilder(copy: false);
      await for (final chunk in response) {
        builder.add(chunk);
      }
      final bytes = builder.takeBytes();
      result.byteLength = bytes.length;

      // ¿Pasa UTF-8 estricto? (lo que hace hoy el cliente real.)
      try {
        final asUtf8 = utf8.decode(bytes); // allowMalformed: false
        result.utf8Strict = true;
        result.decodedAs = 'utf-8';
        result.html = asUtf8;
      } on FormatException {
        result.utf8Strict = false;
        // El cliente real falla aquí; para seguir el diagnóstico de D,
        // decodificamos como latin1 (nunca lanza).
        result.decodedAs = 'latin1 (utf-8 falhou)';
        result.html = latin1.decode(bytes, allowInvalid: true);
      }
    } on Exception catch (e) {
      // Solo el tipo: el mensaje puede contener la URL.
      result.exceptionType = e.runtimeType.toString();
    } finally {
      client.close(force: true);
    }
    return result;
  }

  /// Replica (sin lanzar) los chequeos de `SefazHtmlParser` para reportar qué
  /// selectores aparecen, cuántas líneas hay, cuántas se leen bien, y el número
  /// de cada línea que falló con su campo y la forma enmascarada del valor.
  void _diagnoseParse(String html, StringBuffer out) {
    final Document doc;
    try {
      doc = html_parser.parse(html);
    } on Exception {
      out.writeln('  HTML inválido.');
      return;
    }

    final hasTab = doc.querySelector('#tabResult') != null;
    final rows = doc.querySelectorAll('#tabResult tr');
    final productRows = [
      for (final r in rows)
        if ((_clean(r.querySelector('span.txtTit')?.text) ?? '').isNotEmpty) r,
    ];
    final hasTotal = doc.querySelector('.txtMax') != null;
    final bodyText = doc.body?.text ?? '';
    final dateMatched = RegExp(
      r'Emiss[\u00E3a]o:\s*(\d{2})/(\d{2})/(\d{4})\s+(\d{2}:\d{2}:\d{2})',
    ).hasMatch(bodyText);
    final hasEmissWord = RegExp(r'Emiss', caseSensitive: false).hasMatch(bodyText);
    final hasChave = doc.querySelector('.chave') != null;

    out.writeln('  selectores:');
    out.writeln('    #tabResult: ${hasTab ? 'sim' : 'não'}');
    out.writeln('    linhas <tr>: ${rows.length}');
    out.writeln('    linhas com span.txtTit (candidatas a produto): '
        '${productRows.length}');
    out.writeln('    .txtMax (total): ${hasTotal ? 'sim' : 'não'}');
    out.writeln('    data emissão (regex estrito): ${dateMatched ? 'sim' : 'não'}'
        '${!dateMatched && hasEmissWord ? ' (há "Emiss" mas em outro formato)' : ''}');
    out.writeln('    .chave: ${hasChave ? 'sim' : 'não'}');

    if (productRows.isEmpty) {
      out.writeln('  SEM produtos → ${_classifyNoProducts(html)}');
      return;
    }

    var ok = 0;
    final failures = <String>[];
    for (var i = 0; i < productRows.length; i++) {
      final row = productRows[i];
      final qtdRaw = _labelled(row, '.Rqtd');
      final unitRaw = _labelled(row, '.RvlUnit');
      final totalRaw = row.querySelector('.valor')?.text;
      final bad = <String>[];
      if (_parseDouble(qtdRaw) == null) {
        bad.add('qtd=${_shape(qtdRaw)}');
      }
      if (_parseCents(unitRaw) == null) {
        bad.add('vlUnit=${_shape(unitRaw)}');
      }
      if (_parseCents(totalRaw) == null) {
        bad.add('total=${_shape(totalRaw)}');
      }
      if (bad.isEmpty) {
        ok++;
      } else {
        failures.add('    linha #$i: ${bad.join(', ')}');
      }
    }
    out.writeln('  linhas lidas OK: $ok de ${productRows.length}');
    if (failures.isNotEmpty) {
      out.writeln('  linhas com falha:');
      for (final f in failures) {
        out.writeln(f);
      }
    }
  }

  String _classifyNoProducts(String html) {
    final low = html.toLowerCase();
    if (low.contains('captcha') ||
        low.contains('recaptcha') ||
        low.contains('não sou um rob') ||
        low.contains('robot')) {
      return 'parece captcha';
    }
    if (low.contains('não foi localizada') ||
        low.contains('não encontrada') ||
        low.contains('indispon') ||
        low.contains('não localizado')) {
      return 'nota indisponível';
    }
    return 'página desconhecida';
  }

  // ── Forma enmascarada ───────────────────────────────────────────────────────

  /// `null`/vacío → "(ausente)"; si no, cada dígito→9, cada letra→A, el resto
  /// igual. Ej.: "1.234,56" → "9.999,99".
  String _shape(String? raw) {
    final v = _clean(raw);
    if (v == null) return '(ausente)';
    final sb = StringBuffer('"');
    for (final rune in v.runes) {
      final c = String.fromCharCode(rune);
      if (RegExp(r'[0-9]').hasMatch(c)) {
        sb.write('9');
      } else if (RegExp(r'[A-Za-zÀ-ÿ]').hasMatch(c)) {
        sb.write('A');
      } else {
        sb.write(c);
      }
    }
    sb.write('"');
    return sb.toString();
  }

  // ── Helpers espejo de SefazHtmlParser (solo lectura, no lanzan) ─────────────

  String? _labelled(Element scope, String selector) {
    final el = scope.querySelector(selector);
    if (el == null) return null;
    final label = el.querySelector('strong')?.text ?? '';
    var value = el.text;
    if (label.isNotEmpty) {
      value = value.replaceFirst(label, '');
    }
    return _clean(value);
  }

  String? _clean(String? value) {
    if (value == null) return null;
    final cleaned =
        value.replaceAll('\u00A0', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    return cleaned.isEmpty ? null : cleaned;
  }

  double? _parseDouble(String? value) {
    if (value == null) return null;
    final normalized = value.replaceAll('.', '').replaceAll(',', '.');
    return double.tryParse(normalized);
  }

  int? _parseCents(String? value) {
    final cleaned = _clean(value);
    if (cleaned == null) return null;
    try {
      return Money.parseToCents(cleaned);
    } on FormatException {
      return null;
    }
  }
}

/// Resultado de la etapa C.
class _FetchOutcome {
  int? statusCode;
  int redirects = 0;
  String? finalHost;
  String? mimeType;
  String? headerCharset;
  int byteLength = 0;
  bool? utf8Strict;
  String? decodedAs;
  String? html;
  String? exceptionType;
}
