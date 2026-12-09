import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class ApiResponse {
  const ApiResponse({required this.ok, this.data, this.message = ''});
  final bool ok;
  final dynamic data;
  final String message;
}

class ApiClient {
  ApiClient._();
  static final ApiClient instance = ApiClient._();

  String? token;
  Map<String, dynamic>? currentUser;

  static String get baseUrl {
    const envUrl = String.fromEnvironment('API_BASE_URL');
    if (envUrl.isNotEmpty) return envUrl;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8001/api';
    }
    return 'http://127.0.0.1:8001/api';
  }

  Map<String, String> get _headers => {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        if (token != null && token!.isNotEmpty) 'Authorization': 'Bearer $token',
      };

  Future<ApiResponse> get(String path) async {
    try {
      final res = await http
          .get(Uri.parse('$baseUrl$path'), headers: _headers)
          .timeout(const Duration(seconds: 10));
      return _parse(res);
    } catch (e) {
      return ApiResponse(ok: false, message: 'Gagal terhubung ke server: $e');
    }
  }

  Future<ApiResponse> post(String path, Map<String, dynamic> body) async {
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl$path'),
            headers: _headers,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 10));
      return _parse(res);
    } catch (e) {
      return ApiResponse(ok: false, message: 'Gagal terhubung ke server: $e');
    }
  }

  Future<ApiResponse> put(String path, [Map<String, dynamic>? body]) async {
    try {
      final res = await http
          .put(
            Uri.parse('$baseUrl$path'),
            headers: _headers,
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(const Duration(seconds: 10));
      return _parse(res);
    } catch (e) {
      return ApiResponse(ok: false, message: 'Gagal terhubung ke server: $e');
    }
  }

  Future<ApiResponse> postMultipart(
    String path, {
    required Map<String, String> fields,
    String? fileField,
    Uint8List? fileBytes,
    String? fileName,
  }) async {
    try {
      final req = http.MultipartRequest('POST', Uri.parse('$baseUrl$path'));
      req.headers.addAll({
        'Accept': 'application/json',
        if (token != null && token!.isNotEmpty) 'Authorization': 'Bearer $token',
      });
      req.fields.addAll(fields);

      if (fileField != null && fileBytes != null && fileName != null) {
        req.files.add(
          http.MultipartFile.fromBytes(fileField, fileBytes, filename: fileName),
        );
      }

      final streamed = await req.send().timeout(const Duration(seconds: 15));
      final res = await http.Response.fromStream(streamed);
      return _parse(res);
    } catch (e) {
      return ApiResponse(ok: false, message: 'Gagal mengunggah data: $e');
    }
  }

  ApiResponse _parse(http.Response res) {
    dynamic decoded;
    try {
      decoded = jsonDecode(res.body);
    } catch (_) {
      decoded = null;
    }

    if (res.statusCode >= 200 && res.statusCode < 300) {
      return ApiResponse(
        ok: true,
        data: decoded,
        message: decoded is Map
            ? (decoded['message']?.toString() ?? 'Berhasil')
            : 'Berhasil',
      );
    }

    if (res.statusCode == 401) {
      token = null;
      return const ApiResponse(
        ok: false,
        message: 'Sesi login berakhir atau belum masuk. Silakan login ulang.',
      );
    }

    String errMsg = 'Terjadi kesalahan (${res.statusCode})';
    if (decoded is Map) {
      if (decoded['detail'] != null) {
        errMsg = decoded['detail'].toString();
      } else if (decoded['errors'] is Map &&
          (decoded['errors'] as Map).isNotEmpty) {
        final firstVal = (decoded['errors'] as Map).values.first;
        errMsg = firstVal is List ? firstVal.first.toString() : firstVal.toString();
      } else if (decoded['message'] != null) {
        errMsg = decoded['message'].toString();
      }
    }
    return ApiResponse(ok: false, data: decoded, message: errMsg);
  }
}
