import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// Basis URL API. Ubah saat build:
/// `flutter build web --dart-define=API_BASE_URL=https://temuunair-backend.onrender.com/api`
const String kApiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'https://temuunair-backend.onrender.com/api',
);

class ApiException implements Exception {
  ApiException(this.statusCode, this._message, [this.details]);

  final int statusCode;
  final String _message;
  final Object? details;

  String get message {
    if (statusCode == 413) {
      return 'File terlalu besar. Pilih foto berukuran lebih kecil.';
    }
    if (statusCode == 429) {
      return 'Terlalu banyak percobaan. Tunggu sebentar lalu coba lagi.';
    }
    if (statusCode >= 500 && _message.startsWith('Permintaan gagal')) {
      return 'Server sedang bermasalah. Coba lagi nanti.';
    }
    final data = details;
    final issues = data is Map ? data['issues'] : null;
    if (statusCode != 422 || issues is! List) return _message;
    final messages = <String>{};
    for (final issue in issues.whereType<Map>()) {
      final text = issue['message'];
      if (text is! String || text.trim().isEmpty) continue;
      final label = _fields[issue['path']];
      if (text.startsWith('Too ') ||
          text.startsWith('Invalid ') ||
          text.startsWith('Unrecognized ') ||
          text.startsWith('Required')) {
        messages.add(
          label == null
              ? 'Periksa kembali isian formulir.'
              : '$label tidak valid. Periksa kembali isian.',
        );
      } else {
        messages.add(text);
      }
      if (messages.length == 2) break;
    }
    return messages.isEmpty ? _message : messages.join('\n');
  }

  static const _fields = {
    'name': 'Nama barang',
    'categoryId': 'Kategori',
    'colorCode': 'Warna',
    'colorOther': 'Warna lainnya',
    'locationId': 'Lokasi',
    'description': 'Deskripsi',
    'condition': 'Kondisi barang',
    'ciriKhusus': 'Ciri khusus',
    'imageUploadId': 'Foto',
    'reporterNimNip': 'NIM/NIP pelapor',
    'storage.storageCode': 'Kode rak',
    'adminNotes': 'Catatan admin',
    'email': 'Email',
    'phone': 'Nomor telepon',
    'note': 'Catatan',
    'reason': 'Alasan',
    'meetingLocationId': 'Lokasi pertemuan',
    'qrPayload': 'Kode QR',
    'minScore': 'Ambang kecocokan',
    'rating': 'Rating',
    'nimNip': 'NIM/NIP',
    'password': 'Kata sandi',
    'q': 'Kata pencarian',
  };

  bool get isUnauthorized => statusCode == 401;

  @override
  String toString() => message;
}

/// Klien HTTP tipis untuk backend TemuUNAIR.
/// Semua respons sukses berbentuk `{ "data": ... }`; yang dikembalikan adalah isi `data`.
class ApiClient {
  ApiClient({String? baseUrl, http.Client? client})
    : baseUrl = (baseUrl ?? kApiBaseUrl).replaceAll(RegExp(r'/+$'), ''),
      _client = client ?? http.Client();

  final String baseUrl;
  final http.Client _client;
  String? token;
  static const _timeout = Duration(seconds: 30);

  Map<String, String> get authHeaders => {
    if (token != null && token!.isNotEmpty) 'Authorization': 'Bearer $token',
  };

  /// Adds the bearer token only when loading an image from this API origin.
  /// This avoids leaking credentials to third-party image URLs.
  Map<String, String> headersForUrl(String url) {
    final imageUri = Uri.tryParse(url);
    final apiUri = Uri.tryParse(baseUrl);
    if (imageUri == null || apiUri == null || !imageUri.hasAuthority) {
      return const {};
    }
    if (imageUri.scheme != apiUri.scheme ||
        imageUri.host != apiUri.host ||
        imageUri.port != apiUri.port) {
      return const {};
    }
    return authHeaders;
  }

  /// Dipanggil saat server menjawab 401 (token hilang/kedaluwarsa).
  void Function()? onUnauthorized;

  Map<String, String> _headers({bool json = true}) {
    return {
      if (json) 'Content-Type': 'application/json',
      if (token != null && token!.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  Uri _uri(String path, [Map<String, Object?>? query]) {
    final normalized = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('$baseUrl$normalized');
    if (query == null || query.isEmpty) return uri;
    final params = <String, String>{};
    query.forEach((key, value) {
      if (value == null) return;
      if (value is Iterable) {
        for (final item in value) {
          params.putIfAbsent(key, () => item.toString());
        }
      } else {
        params[key] = value.toString();
      }
    });
    return uri.replace(queryParameters: {...uri.queryParameters, ...params});
  }

  Future<dynamic> get(String path, {Map<String, Object?>? query}) {
    return _send(
      () => _client.get(_uri(path, query), headers: _headers(json: false)),
    );
  }

  Future<dynamic> post(
    String path, {
    Object? body,
    Map<String, Object?>? query,
  }) {
    return _send(
      () => _client.post(
        _uri(path, query),
        headers: _headers(),
        body: body == null ? null : jsonEncode(body),
      ),
    );
  }

  Future<dynamic> patch(String path, {Object? body}) {
    return _send(
      () => _client.patch(
        _uri(path),
        headers: _headers(),
        body: body == null ? null : jsonEncode(body),
      ),
    );
  }

  Future<dynamic> put(String path, {Object? body}) {
    return _send(
      () => _client.put(
        _uri(path),
        headers: _headers(),
        body: body == null ? null : jsonEncode(body),
      ),
    );
  }

  Future<dynamic> delete(String path) {
    return _send(() => _client.delete(_uri(path), headers: _headers()));
  }

  /// Unggah multipart (`file` + `purpose`) ke `/uploads`.
  Future<dynamic> upload({
    required Uint8List bytes,
    required String filename,
    required String purpose,
  }) async {
    try {
      final request = http.MultipartRequest('POST', _uri('/uploads'))
        ..headers.addAll(authHeaders)
        ..fields['purpose'] = purpose
        ..files.add(
          http.MultipartFile.fromBytes('file', bytes, filename: filename),
        );
      final streamed = await _client.send(request).timeout(_timeout);
      final response = await http.Response.fromStream(streamed)
          .timeout(_timeout);
      return _decode(response);
    } on TimeoutException {
      throw ApiException(
        408,
        'Server tidak merespons. Periksa koneksi lalu coba lagi.',
      );
    } on http.ClientException {
      throw ApiException(
        0,
        'Unggahan terputus. Periksa koneksi dan pilih ulang foto.',
      );
    }
  }

  Future<dynamic> _send(Future<http.Response> Function() run) async {
    try {
      return _decode(await run().timeout(_timeout));
    } on TimeoutException {
      throw ApiException(
        408,
        'Server tidak merespons. Periksa koneksi lalu coba lagi.',
      );
    } on http.ClientException {
      throw ApiException(
        0,
        'Tidak dapat terhubung ke server. Periksa koneksi internet.',
      );
    }
  }

  dynamic _decode(http.Response response) {
    if (response.statusCode == 401) {
      onUnauthorized?.call();
    }
    dynamic parsed;
    if (response.body.isNotEmpty) {
      try {
        parsed = jsonDecode(response.body);
      } catch (_) {
        parsed = response.body;
      }
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = parsed is Map && parsed['error'] is String
          ? parsed['error'] as String
          : 'Permintaan gagal (HTTP ${response.statusCode}).';
      throw ApiException(
        response.statusCode,
        message,
        parsed is Map ? parsed['details'] : parsed,
      );
    }
    if (parsed is Map<String, dynamic> && parsed.containsKey('data')) {
      return parsed['data'];
    }
    return parsed;
  }
}
