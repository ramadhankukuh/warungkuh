import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../env.dart';

/// Kesalahan jaringan/API dengan pesan Indonesia.
class ApiException implements Exception {
  ApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Klien HTTP tipis: base URL dari --dart-define, error diubah pesan Indonesia.
class ApiClient {
  ApiClient({http.Client? client, String? baseUrl})
      : _client = client ?? http.Client(),
        _base = baseUrl ?? apiBaseUrl;

  final http.Client _client;
  final String _base;

  /// false saat API_BASE_URL tidak di-set (mode offline).
  bool get aktif => _base.isNotEmpty;

  Future<dynamic> getJson(String path, {String? token}) =>
      _send('GET', path, token: token);

  Future<dynamic> postJson(String path, Map<String, dynamic> body,
          {String? token}) =>
      _send('POST', path, body: body, token: token);

  Future<dynamic> putJson(String path, Map<String, dynamic> body,
          {String? token}) =>
      _send('PUT', path, body: body, token: token);

  Future<dynamic> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    String? token,
  }) async {
    if (_base.isEmpty) throw ApiException('Mode offline');
    try {
      final req = http.Request(method, Uri.parse(_base).resolve(path));
      if (token != null) req.headers['Authorization'] = 'Bearer $token';
      if (body != null) {
        req.headers['content-type'] = 'application/json';
        req.body = jsonEncode(body);
      }
      final res =
          await _client.send(req).timeout(const Duration(seconds: 8));
      if (res.statusCode != 200 && res.statusCode != 201) {
        throw ApiException(await _pesan(res));
      }
      return jsonDecode(utf8.decode(await res.stream.toBytes()));
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Tidak bisa terhubung ke server');
    }
  }

  Future<String> _pesan(http.StreamedResponse res) async {
    // Ambil pesan "error" dari backend bila ada.
    try {
      final data = jsonDecode(utf8.decode(await res.stream.toBytes()));
      if (data is Map && data['error'] is String) return data['error'] as String;
    } catch (_) {}
    switch (res.statusCode) {
      case 401:
      case 403:
        return 'Sesi berakhir, silakan login ulang';
      case 404:
        return 'Data tidak ditemukan';
      case 500:
      case 502:
      case 503:
        return 'Server sedang bermasalah, coba lagi nanti';
      default:
        return 'Terjadi kesalahan, coba lagi';
    }
  }
}
