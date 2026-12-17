import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

class ApiException implements Exception {
  const ApiException(this.statusCode, this.code, this.message);

  final int statusCode;
  final String code;
  final String message;

  bool get isNetwork => code == 'NETWORK';
  bool get isUnauthorized => statusCode == 401;

  @override
  String toString() => 'ApiException($statusCode, $code): $message';
}

class ApiClient {
  ApiClient({String? baseUrl, this.language = 'id'})
    : baseUrl = baseUrl ?? defaultBaseUrl;

  static String get defaultBaseUrl {
    const configured = String.fromEnvironment('API_BASE_URL');
    if (configured.isNotEmpty) return configured;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000';
    }
    return 'http://127.0.0.1:8000';
  }

  final String baseUrl;
  String language;
  String? accessToken;
  String? refreshToken;

  void Function(String access, String refresh)? onTokensRefreshed;
  VoidCallback? onSessionExpired;

  void setTokens(String? access, String? refresh) {
    accessToken = access;
    refreshToken = refresh;
  }

  void clearTokens() {
    accessToken = null;
    refreshToken = null;
  }

  Map<String, String> get authHeaders {
    final token = accessToken;
    return {if (token != null) 'Authorization': 'Bearer $token'};
  }

  Uri uri(String path, [Map<String, String>? query]) {
    final normalized = path.startsWith('/') ? path : '/$path';
    final parsed = Uri.parse('$baseUrl$normalized');
    if (query == null || query.isEmpty) return parsed;
    return parsed.replace(queryParameters: query);
  }

  String resolveUrl(String path) {
    if (path.isEmpty) return path;
    if (path.startsWith('http://') || path.startsWith('https://')) return path;
    return path.startsWith('/') ? '$baseUrl$path' : '$baseUrl/$path';
  }

  Map<String, String> _headers({bool auth = true, bool json = true}) {
    final headers = <String, String>{
      'Accept': 'application/json',
      'Accept-Language': language,
    };
    if (json) headers['Content-Type'] = 'application/json';
    if (auth && accessToken != null) {
      headers['Authorization'] = 'Bearer $accessToken';
    }
    return headers;
  }

  Future<http.Response> _request(
    Future<http.Response> Function() send, {
    bool auth = true,
    bool retry = true,
    Duration timeout = const Duration(seconds: 45),
  }) async {
    http.Response response;
    try {
      response = await send().timeout(timeout);
    } on TimeoutException {
      throw const ApiException(
        0,
        'NETWORK',
        'Koneksi ke server terlalu lama. Periksa jaringanmu.',
      );
    } on http.ClientException {
      throw const ApiException(
        0,
        'NETWORK',
        'Tidak dapat terhubung ke server. Periksa koneksi internet.',
      );
    } catch (error) {
      if (error is ApiException) rethrow;
      throw ApiException(0, 'NETWORK', error.toString());
    }

    if (response.statusCode == 401 && auth && retry && refreshToken != null) {
      final refreshed = await _refresh();
      if (refreshed) {
        return _request(send, auth: auth, retry: false);
      }
      onSessionExpired?.call();
    }
    return response;
  }

  Future<bool> _refresh() async {
    final token = refreshToken;
    if (token == null) return false;
    try {
      final response = await http
          .post(
            uri('/api/v1/auth/refresh'),
            headers: const {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'refresh_token': token}),
          )
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) return false;
      final body = jsonDecode(response.body);
      if (body is! Map) return false;
      final access = body['access_token']?.toString();
      final refresh = body['refresh_token']?.toString();
      if (access == null || refresh == null) return false;
      accessToken = access;
      refreshToken = refresh;
      onTokensRefreshed?.call(access, refresh);
      return true;
    } catch (_) {
      return false;
    }
  }

  dynamic _decodeBody(http.Response response) {
    dynamic body;
    if (response.body.isNotEmpty) {
      try {
        body = jsonDecode(utf8.decode(response.bodyBytes));
      } catch (_) {
        body = null;
      }
    }
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return body;
    }
    var code = 'HTTP_${response.statusCode}';
    var message = 'Terjadi kesalahan pada server.';
    if (body is Map && body['error'] is Map) {
      final error = body['error'] as Map;
      code = (error['code'] ?? code).toString();
      message = (error['message'] ?? message).toString();
    }
    throw ApiException(response.statusCode, code, message);
  }

  Map<String, dynamic> _asMap(dynamic body) {
    if (body is Map) return Map<String, dynamic>.from(body);
    return <String, dynamic>{};
  }

  Future<Map<String, dynamic>> getJson(
    String path, {
    Map<String, String>? query,
    bool auth = true,
  }) async {
    final response = await _request(
      () => http.get(uri(path, query), headers: _headers(auth: auth)),
      auth: auth,
    );
    return _asMap(_decodeBody(response));
  }

  Future<Map<String, dynamic>> postJson(
    String path, {
    Object? body,
    bool auth = true,
  }) async {
    final response = await _request(
      () => http.post(
        uri(path),
        headers: _headers(auth: auth),
        body: body == null ? null : jsonEncode(body),
      ),
      auth: auth,
    );
    return _asMap(_decodeBody(response));
  }

  Future<Map<String, dynamic>> patchJson(
    String path, {
    Object? body,
    bool auth = true,
  }) async {
    final response = await _request(
      () => http.patch(
        uri(path),
        headers: _headers(auth: auth),
        body: body == null ? null : jsonEncode(body),
      ),
      auth: auth,
    );
    return _asMap(_decodeBody(response));
  }

  Future<Map<String, dynamic>> deleteJson(
    String path, {
    bool auth = true,
  }) async {
    final response = await _request(
      () => http.delete(uri(path), headers: _headers(auth: auth)),
      auth: auth,
    );
    return _asMap(_decodeBody(response));
  }

  Future<Map<String, dynamic>> uploadBytes(
    String path,
    Uint8List bytes, {
    String field = 'file',
    String filename = 'upload.jpg',
    String contentType = 'image/jpeg',
    bool auth = true,
  }) async {
    final response = await _request(
      () async {
        final request = http.MultipartRequest('POST', uri(path));
        request.headers.addAll(_headers(auth: auth, json: false));
        request.files.add(
          http.MultipartFile.fromBytes(
            field,
            bytes,
            filename: filename,
            contentType: MediaType.parse(contentType),
          ),
        );
        final streamed = await request.send();
        return http.Response.fromStream(streamed);
      },
      auth: auth,
      timeout: const Duration(seconds: 120),
    );
    return _asMap(_decodeBody(response));
  }

  Future<Uint8List> fetchBytes(String path) async {
    final response = await _request(
      () => http.get(Uri.parse(resolveUrl(path)), headers: authHeaders),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(
        response.statusCode,
        'IMAGE_ERROR',
        'Gambar gagal dimuat.',
      );
    }
    return response.bodyBytes;
  }

  Future<bool> ping() async {
    try {
      final response = await http
          .get(uri('/api/v1/healthz'))
          .timeout(const Duration(seconds: 5));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }
}
