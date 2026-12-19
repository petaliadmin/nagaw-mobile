import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// Erreur renvoyée par l'API Nagaw (`{ "error": { "code", "message" } }`)
/// ou par le réseau ([code] `NETWORK`).
class ApiException implements Exception {
  const ApiException({required this.status, required this.code, required this.message});

  final int status;
  final String code;
  final String message;

  bool get isNetwork => code == 'NETWORK';

  @override
  String toString() => 'ApiException($status, $code): $message';
}

/// Client HTTP minimal : préfixe `/api/v1`, jeton Supabase, boutique active
/// (`X-Organization-Id`), erreurs normalisées, délai de 20 s.
class ApiClient {
  ApiClient({required String baseUrl, http.Client? httpClient})
      : _base = Uri.parse(baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl),
        _http = httpClient ?? http.Client();

  final Uri _base;
  final http.Client _http;
  static const _timeout = Duration(seconds: 20);

  String? accessToken;
  String? organizationId;

  Uri _uri(String path, [Map<String, String>? query]) => _base.replace(
        path: '${_base.path}/api/v1$path',
        queryParameters: query == null || query.isEmpty ? null : query,
      );

  Map<String, String> get _headers => {
        HttpHeaders.acceptHeader: 'application/json',
        HttpHeaders.contentTypeHeader: 'application/json; charset=utf-8',
        if (accessToken != null) HttpHeaders.authorizationHeader: 'Bearer $accessToken',
        if (organizationId != null) 'X-Organization-Id': organizationId!,
      };

  Future<dynamic> get(String path, {Map<String, String>? query}) =>
      _send(() => _http.get(_uri(path, query), headers: _headers));

  Future<dynamic> post(String path, Object body) =>
      _send(() => _http.post(_uri(path), headers: _headers, body: jsonEncode(body)));

  /// Fichier binaire (PDF…). Les erreurs restent au format JSON de l'API.
  Future<Uint8List> getBytes(String path) async {
    final http.Response res;
    try {
      res = await _http
          .get(_uri(path), headers: {..._headers, HttpHeaders.acceptHeader: '*/*'})
          .timeout(const Duration(seconds: 45));
    } on TimeoutException {
      throw const ApiException(status: 0, code: 'NETWORK', message: 'Le serveur ne répond pas. Vérifiez la connexion.');
    } on SocketException {
      throw const ApiException(status: 0, code: 'NETWORK', message: 'Pas de connexion internet.');
    } on http.ClientException catch (e) {
      throw ApiException(status: 0, code: 'NETWORK', message: 'Connexion impossible (${e.message}).');
    }
    if (res.statusCode >= 200 && res.statusCode < 300) return res.bodyBytes;
    final json = _tryDecode(utf8.decode(res.bodyBytes, allowMalformed: true));
    final error = json is Map<String, dynamic> ? json['error'] : null;
    throw ApiException(
      status: res.statusCode,
      code: error is Map<String, dynamic> ? (error['code'] as String? ?? 'HTTP_${res.statusCode}') : 'HTTP_${res.statusCode}',
      message: error is Map<String, dynamic> ? (error['message'] as String? ?? 'Erreur ${res.statusCode}') : 'Erreur du serveur (${res.statusCode}).',
    );
  }

  Future<dynamic> _send(Future<http.Response> Function() call) async {
    final http.Response res;
    try {
      res = await call().timeout(_timeout);
    } on TimeoutException {
      throw const ApiException(status: 0, code: 'NETWORK', message: 'Le serveur ne répond pas. Vérifiez la connexion.');
    } on SocketException {
      throw const ApiException(status: 0, code: 'NETWORK', message: 'Pas de connexion internet.');
    } on http.ClientException catch (e) {
      throw ApiException(status: 0, code: 'NETWORK', message: 'Connexion impossible (${e.message}).');
    }

    final text = utf8.decode(res.bodyBytes);
    final dynamic json = text.isEmpty ? null : _tryDecode(text);
    if (res.statusCode >= 200 && res.statusCode < 300) return json;

    final error = json is Map<String, dynamic> ? json['error'] : null;
    if (error is Map<String, dynamic>) {
      throw ApiException(
        status: res.statusCode,
        code: (error['code'] as String?) ?? 'HTTP_${res.statusCode}',
        message: (error['message'] as String?) ?? 'Erreur ${res.statusCode}',
      );
    }
    throw ApiException(status: res.statusCode, code: 'HTTP_${res.statusCode}', message: 'Erreur du serveur (${res.statusCode}).');
  }

  static dynamic _tryDecode(String text) {
    try {
      return jsonDecode(text);
    } on FormatException {
      return null;
    }
  }
}

/// UUID v4 pour `clientOperationId` (idempotence des écritures, ADR-020).
String uuidV4() {
  final r = Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  String hex(int from, int to) => b.sublist(from, to).map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
}
