import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../constants/api_constants.dart';
import '../utils/map_utils.dart';

class ApiException implements Exception {
  final int statusCode;
  final String code;
  final String message;

  ApiException({
    required this.statusCode,
    required this.code,
    required this.message,
  });

  @override
  String toString() => message;
}

class ApiService {
  static const FlutterSecureStorage _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  static const String _tokenKey = 'jwt_token';
  static const Duration _timeoutDuration = Duration(seconds: 15);

  static Future<String?> getToken() async {
    return await _storage.read(key: _tokenKey);
  }

  static Future<void> saveToken(String token) async {
    await _storage.write(key: _tokenKey, value: token);
  }

  static Future<void> deleteToken() async {
    await _storage.delete(key: _tokenKey);
  }

  static Future<Map<String, String>> _headers() async {
    final token = await getToken();
    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  static dynamic _handleResponse(http.Response response) {
    try {
      final jsonBody =
          toStringKeyed(jsonDecode(response.body)) as Map<String, dynamic>;
      final bool success = jsonBody['success'] ?? false;

      if (success) {
        return toStringKeyed(jsonBody['data']);
      } else {
        final error = jsonBody['error'] as Map<String, dynamic>?;
        final code = error?['code']?.toString() ?? 'ERROR';
        final message =
            error?['message']?.toString() ?? 'Terjadi kesalahan sistem.';

        if (response.statusCode == 401 &&
            (code == 'SESSION_REVOKED' || code == 'UNAUTHORIZED')) {
          deleteToken();
        }

        throw ApiException(
          statusCode: response.statusCode,
          code: code,
          message: message,
        );
      }
    } on FormatException {
      throw ApiException(
        statusCode: response.statusCode,
        code: 'PARSE_ERROR',
        message: 'Respon server tidak valid: ${response.statusCode}',
      );
    }
  }

  static Future<dynamic> get(
    String endpoint, {
    Map<String, String>? queryParams,
  }) async {
    try {
      Uri uri = Uri.parse('${ApiConstants.baseUrl}$endpoint');
      if (queryParams != null && queryParams.isNotEmpty) {
        uri = uri.replace(queryParameters: queryParams);
      }

      final headers = await _headers();
      final response = await http
          .get(uri, headers: headers)
          .timeout(_timeoutDuration);
      return _handleResponse(response);
    } on TimeoutException {
      throw ApiException(
        statusCode: 408,
        code: 'CONNECTION_TIMEOUT',
        message: 'Koneksi ke server timeout (15s). Periksa koneksi internet Anda lalu coba lagi.',
      );
    } on SocketException catch (e) {
      throw ApiException(
        statusCode: 503,
        code: 'SERVER_UNREACHABLE',
        message:
            'Tidak dapat terhubung ke ${ApiConstants.baseUrl}. Periksa koneksi internet Anda. (${e.message})',
      );
    }
  }

  static Future<String> getRaw(
    String endpoint, {
    Map<String, String>? queryParams,
  }) async {
    try {
      Uri uri = Uri.parse('${ApiConstants.baseUrl}$endpoint');
      if (queryParams != null && queryParams.isNotEmpty) {
        uri = uri.replace(queryParameters: queryParams);
      }

      final headers = await _headers();
      final response = await http
          .get(uri, headers: headers)
          .timeout(_timeoutDuration);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return response.body;
      }
      throw ApiException(
        statusCode: response.statusCode,
        code: 'RAW_REQUEST_FAILED',
        message: 'Gagal mengunduh data (${response.statusCode}).',
      );
    } on TimeoutException {
      throw ApiException(
        statusCode: 408,
        code: 'CONNECTION_TIMEOUT',
        message: 'Koneksi ke server timeout (15s). Periksa koneksi internet Anda lalu coba lagi.',
      );
    } on SocketException catch (e) {
      throw ApiException(
        statusCode: 503,
        code: 'SERVER_UNREACHABLE',
        message:
            'Tidak dapat terhubung ke ${ApiConstants.baseUrl}. Periksa koneksi internet Anda. (${e.message})',
      );
    }
  }

  static Future<dynamic> post(
    String endpoint, {
    dynamic body,
    Duration timeout = _timeoutDuration,
  }) async {
    try {
      final uri = Uri.parse('${ApiConstants.baseUrl}$endpoint');
      final headers = await _headers();
      final response = await http
          .post(
            uri,
            headers: headers,
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(timeout);
      return _handleResponse(response);
    } on TimeoutException {
      throw ApiException(
        statusCode: 408,
        code: 'CONNECTION_TIMEOUT',
        message:
            'Koneksi ke server timeout (${timeout.inSeconds}s). Periksa koneksi internet Anda lalu coba lagi.',
      );
    } on SocketException catch (e) {
      throw ApiException(
        statusCode: 503,
        code: 'SERVER_UNREACHABLE',
        message:
            'Tidak dapat terhubung ke ${ApiConstants.baseUrl}. Periksa koneksi internet Anda. (${e.message})',
      );
    }
  }

  static Future<dynamic> put(String endpoint, {dynamic body}) async {
    try {
      final uri = Uri.parse('${ApiConstants.baseUrl}$endpoint');
      final headers = await _headers();
      final response = await http
          .put(
            uri,
            headers: headers,
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(_timeoutDuration);
      return _handleResponse(response);
    } on TimeoutException {
      throw ApiException(
        statusCode: 408,
        code: 'CONNECTION_TIMEOUT',
        message: 'Koneksi ke server timeout (15s). Periksa koneksi internet Anda lalu coba lagi.',
      );
    } on SocketException catch (e) {
      throw ApiException(
        statusCode: 503,
        code: 'SERVER_UNREACHABLE',
        message:
            'Tidak dapat terhubung ke ${ApiConstants.baseUrl}. Periksa koneksi internet Anda. (${e.message})',
      );
    }
  }

  static Future<dynamic> patch(String endpoint, {dynamic body}) async {
    try {
      final uri = Uri.parse('${ApiConstants.baseUrl}$endpoint');
      final headers = await _headers();
      final response = await http
          .patch(
            uri,
            headers: headers,
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(_timeoutDuration);
      return _handleResponse(response);
    } on TimeoutException {
      throw ApiException(
        statusCode: 408,
        code: 'CONNECTION_TIMEOUT',
        message: 'Koneksi ke server timeout (15s). Periksa koneksi internet Anda lalu coba lagi.',
      );
    } on SocketException catch (e) {
      throw ApiException(
        statusCode: 503,
        code: 'SERVER_UNREACHABLE',
        message:
            'Tidak dapat terhubung ke ${ApiConstants.baseUrl}. Periksa koneksi internet Anda. (${e.message})',
      );
    }
  }

  static Future<dynamic> postMultipart(
    String endpoint, {
    Map<String, String>? fields,
    String? fileFieldName,
    File? file,
    List<File>? files,
    String filesFieldName = 'images',
    Duration timeout = const Duration(seconds: 35),
  }) async {
    try {
      final uri = Uri.parse('${ApiConstants.baseUrl}$endpoint');
      final request = http.MultipartRequest('POST', uri);

      final token = await getToken();
      if (token != null && token.isNotEmpty) {
        request.headers['Authorization'] = 'Bearer $token';
      }

      if (fields != null) {
        request.fields.addAll(fields);
      }

      if (file != null && fileFieldName != null) {
        request.files.add(
          await http.MultipartFile.fromPath(fileFieldName, file.path),
        );
      }

      if (files != null && files.isNotEmpty) {
        for (final f in files) {
          request.files.add(
            await http.MultipartFile.fromPath(filesFieldName, f.path),
          );
        }
      }

      final streamedResponse = await request.send().timeout(timeout);
      final response = await http.Response.fromStream(streamedResponse);
      return _handleResponse(response);
    } on TimeoutException {
      throw ApiException(
        statusCode: 408,
        code: 'CONNECTION_TIMEOUT',
        message: 'Unggah berkas timeout. Pastikan ukuran file wajar dan koneksi stabil.',
      );
    } on SocketException catch (e) {
      throw ApiException(
        statusCode: 503,
        code: 'SERVER_UNREACHABLE',
        message:
            'Tidak dapat terhubung ke ${ApiConstants.baseUrl}: ${e.message}',
      );
    }
  }

  static Future<dynamic> putMultipart(
    String endpoint, {
    Map<String, String>? fields,
    String? fileFieldName,
    File? file,
  }) async {
    try {
      final uri = Uri.parse('${ApiConstants.baseUrl}$endpoint');
      final request = http.MultipartRequest('PUT', uri);

      final token = await getToken();
      if (token != null && token.isNotEmpty) {
        request.headers['Authorization'] = 'Bearer $token';
      }

      if (fields != null) {
        request.fields.addAll(fields);
      }

      if (file != null && fileFieldName != null) {
        request.files.add(
          await http.MultipartFile.fromPath(fileFieldName, file.path),
        );
      }

      final streamedResponse = await request.send().timeout(
        const Duration(seconds: 25),
      );
      final response = await http.Response.fromStream(streamedResponse);
      return _handleResponse(response);
    } on TimeoutException {
      throw ApiException(
        statusCode: 408,
        code: 'CONNECTION_TIMEOUT',
        message: 'Unggah berkas timeout. Pastikan ukuran file wajar dan koneksi stabil.',
      );
    } on SocketException catch (e) {
      throw ApiException(
        statusCode: 503,
        code: 'SERVER_UNREACHABLE',
        message:
            'Tidak dapat terhubung ke ${ApiConstants.baseUrl}: ${e.message}',
      );
    }
  }

  static Future<dynamic> delete(String endpoint) async {
    try {
      final uri = Uri.parse('${ApiConstants.baseUrl}$endpoint');
      final headers = await _headers();
      final response = await http
          .delete(uri, headers: headers)
          .timeout(_timeoutDuration);
      return _handleResponse(response);
    } on TimeoutException {
      throw ApiException(
        statusCode: 408,
        code: 'CONNECTION_TIMEOUT',
        message: 'Koneksi ke server timeout (15s). Periksa koneksi internet Anda lalu coba lagi.',
      );
    } on SocketException catch (e) {
      throw ApiException(
        statusCode: 503,
        code: 'SERVER_UNREACHABLE',
        message:
            'Tidak dapat terhubung ke ${ApiConstants.baseUrl}. Periksa koneksi internet Anda. (${e.message})',
      );
    }
  }
}
