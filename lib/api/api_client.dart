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

  Future<dynamic> getJson(String path) async {
    if (_base.isEmpty) throw ApiException('Mode offline');
    try {
      final res = await _client
          .get(Uri.parse(_base).resolve(path))
          .timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) throw ApiException(_pesan(res.statusCode));
      return jsonDecode(utf8.decode(res.bodyBytes));
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Tidak bisa terhubung ke server');
    }
  }

  String _pesan(int code) {
    switch (code) {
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
