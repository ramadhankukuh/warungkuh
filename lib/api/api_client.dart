import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../env.dart';

/// Kesalahan jaringan/API dengan pesan Indonesia.
class ApiException implements Exception {
  ApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Deteksi MIME gambar dari magic bytes (fallback ekstensi, lalu JPEG).
String _mimeGambar(Uint8List b, String nama) {
  if (b.length >= 3 && b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF) {
    return 'image/jpeg';
  }
  if (b.length >= 8 &&
      b[0] == 0x89 &&
      b[1] == 0x50 &&
      b[2] == 0x4E &&
      b[3] == 0x47) {
    return 'image/png';
  }
  if (b.length >= 12 &&
      b[0] == 0x52 &&
      b[1] == 0x49 &&
      b[2] == 0x46 &&
      b[3] == 0x46 &&
      b[8] == 0x57 &&
      b[9] == 0x45 &&
      b[10] == 0x42 &&
      b[11] == 0x50) {
    return 'image/webp';
  }
  final n = nama.toLowerCase();
  if (n.endsWith('.png')) return 'image/png';
  if (n.endsWith('.webp')) return 'image/webp';
  return 'image/jpeg';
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

  Future<dynamic> deleteJson(String path, {String? token}) =>
      _send('DELETE', path, token: token);

  /// Unduh respons biner (mis. foto bukti bayar).
  Future<Uint8List> getBytes(String path, {String? token}) async {
    if (_base.isEmpty) throw ApiException('Mode offline');
    try {
      final req = http.Request('GET', Uri.parse(_base).resolve(path));
      if (token != null) req.headers['Authorization'] = 'Bearer $token';
      final res = await _client.send(req).timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) {
        throw ApiException(await _pesan(res));
      }
      return await res.stream.toBytes();
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Tidak bisa terhubung ke server');
    }
  }

  /// Upload multipart satu file (mis. bukti pembayaran / foto produk).
  Future<dynamic> postMultipart(
    String path, {
    required String fileField,
    required Uint8List bytes,
    required String filename,
    String? token,
  }) async {
    if (_base.isEmpty) throw ApiException('Mode offline');
    try {
      final req = http.MultipartRequest('POST', Uri.parse(_base).resolve(path))
        ..files.add(http.MultipartFile.fromBytes(
          fileField,
          bytes,
          filename: filename,
          contentType: MediaType.parse(_mimeGambar(bytes, filename)),
        ));
      if (token != null) req.headers['Authorization'] = 'Bearer $token';
      final res = await _client.send(req).timeout(const Duration(seconds: 15));
      if (res.statusCode != 200 && res.statusCode != 201) {
        throw ApiException(await _pesan(res));
      }
      final body = await res.stream.toBytes();
      if (body.isEmpty) return null;
      return jsonDecode(utf8.decode(body));
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Tidak bisa terhubung ke server');
    }
  }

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
