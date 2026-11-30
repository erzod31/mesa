import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

class ApiError implements Exception {
  final int code;
  final String message;
  ApiError(this.code, this.message);
  @override
  String toString() => message;
}

/// HTTP transport for the family server. Kept separate from the store so the
/// request/retry/validation logic is testable and doesn't grow the state class.
class MesaApi {
  MesaApi(this.client, this._url, this._token);
  final http.Client client;
  final String Function() _url;
  final String Function() _token;

  Future<dynamic> request(
    String method,
    String path, {
    Object? body,
    Uint8List? binaryBody,
    bool authorized = true,
    String? target,
    Duration? responseTimeout,
  }) async {
    final base = target ?? _url();
    if (base.isEmpty) {
      throw Exception(
        'Conecta el ordenador con Mesa para consultar o importar esta fuente.',
      );
    }
    final retryable = method == 'GET' || path == '/v1/push';
    final encoded = body == null ? null : jsonEncode(body);
    http.Response? res;
    for (var attempt = 0; attempt < (retryable ? 3 : 1); attempt++) {
      try {
        final req = http.Request(method, Uri.parse('$base$path'))
          ..followRedirects = false;
        req.headers['Content-Type'] = binaryBody == null
            ? 'application/json'
            : 'application/octet-stream';
        if (authorized) req.headers['Authorization'] = 'Bearer ${_token()}';
        if (binaryBody != null) {
          req.bodyBytes = binaryBody;
        } else if (encoded != null) {
          req.body = encoded;
        }
        final streamed = await client
            .send(req)
            .timeout(
              responseTimeout ??
                  Duration(
                    seconds: path == '/v1/translate-recipe'
                        ? 180
                        : path == '/v1/import-url'
                        ? 35
                        : path.startsWith('/v1/catalog/')
                        ? 35
                        : 20,
                  ),
            );
        final bytes = <int>[];
        await for (final chunk in streamed.stream.timeout(
          const Duration(seconds: 30),
        )) {
          if (bytes.length + chunk.length > 32_000_000) {
            throw Exception(
              'La respuesta es demasiado grande. Reintenta para descargarla por partes.',
            );
          }
          bytes.addAll(chunk);
        }
        res = http.Response.bytes(
          bytes,
          streamed.statusCode,
          headers: streamed.headers,
        );
        if (retryable &&
            [429, 502, 503, 504].contains(res.statusCode) &&
            attempt < 2) {
          await Future<void>.delayed(
            Duration(milliseconds: 400 * (attempt + 1)),
          );
          continue;
        }
        break;
      } on TimeoutException {
        if (!retryable || attempt == 2) rethrow;
        await Future<void>.delayed(Duration(milliseconds: 400 * (attempt + 1)));
      } on http.ClientException {
        if (!retryable || attempt == 2) rethrow;
        await Future<void>.delayed(Duration(milliseconds: 400 * (attempt + 1)));
      }
    }
    if (res == null) throw Exception('No se pudo recibir la receta.');
    dynamic value;
    try {
      value = jsonDecode(res.body);
    } catch (_) {
      throw Exception('El servidor devolvió una respuesta no válida.');
    }
    if (res.statusCode >= 400) {
      throw ApiError(
        res.statusCode,
        value is Map ? '${value['detail']}' : 'Error de conexión',
      );
    }
    return value;
  }

  String validateUrl(String value) {
    final clean = value.trim().replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.tryParse(clean);
    if (uri == null ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        (uri.path.isNotEmpty && uri.path != '/') ||
        uri.hasQuery ||
        uri.hasFragment ||
        (uri.scheme != 'https' &&
            !(uri.scheme == 'http' &&
                ['127.0.0.1', 'localhost', '10.0.2.2'].contains(uri.host)))) {
      throw Exception(
        'Usa la dirección HTTPS de Tailscale. HTTP solo se permite en este ordenador o en el emulador.',
      );
    }
    return clean;
  }
}
