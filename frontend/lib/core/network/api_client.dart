/// HTTP client for Dramatix API with JWT authentication.
///
/// Wraps the Dart `http` package to provide typed GET/POST/PATCH/DELETE
/// methods that automatically attach the Firebase JWT Authorization header
/// and handle JSON serialization/deserialization.
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

import 'package:dramatix/core/constants/app_config.dart';
import 'package:dramatix/features/auth/data/repositories/auth_repository.dart';

/// Raised when the API returns a non-2xx status code.
class ApiException implements Exception {
  final int statusCode;
  final String message;

  const ApiException(this.statusCode, this.message);

  @override
  String toString() => 'ApiException($statusCode): $message';
}

/// Authenticated HTTP client for the Dramatix API.
class ApiClient {
  ApiClient({required AuthRepository authRepository})
      : _authRepository = authRepository,
        _httpClient = http.Client();

  final AuthRepository _authRepository;
  final http.Client _httpClient;

  // -------------------------------------------------------------------------
  // Public HTTP methods
  // -------------------------------------------------------------------------

  /// Send a GET request to [path] (appended to the API base URL).
  ///
  /// Returns the decoded JSON body as a `Map<String, dynamic>`.
  /// Throws [ApiException] on non-2xx responses.
  Future<Map<String, dynamic>> get(String path) async {
    final response = await _send('GET', path);
    return _decodeResponse(response);
  }

  /// Send a GET request that returns a JSON list.
  Future<List<dynamic>> getList(String path) async {
    final response = await _send('GET', path);
    final decoded = json.decode(response.body);
    if (decoded is List) return decoded;
    throw ApiException(response.statusCode, 'Expected a JSON array');
  }

  /// Send a POST request with an optional [body].
  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final response = await _send('POST', path, body: body);
    return _decodeResponse(response);
  }

  /// Send a PATCH request with an optional [body].
  Future<Map<String, dynamic>> patch(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final response = await _send('PATCH', path, body: body);
    return _decodeResponse(response);
  }

  /// Send a PUT request with an optional [body].
  Future<Map<String, dynamic>> put(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final response = await _send('PUT', path, body: body);
    return _decodeResponse(response);
  }

  /// Send a DELETE request.
  Future<void> delete(String path) async {
    final response = await _send('DELETE', path);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(
        response.statusCode,
        _extractMessage(response.body),
      );
    }
  }

  /// Upload a file via multipart/form-data POST request.
  ///
  /// [path] is appended to the API base URL.
  /// [filePath] is the absolute path to the file on the device.
  /// [fieldName] is the form field name (default: "file").
  ///
  /// Returns the decoded JSON response body.
  /// Throws [ApiException] on non-2xx responses.
  Future<Map<String, dynamic>> uploadFile(
    String path, {
    required String filePath,
    String fieldName = 'file',
  }) async {
    final uri = Uri.parse('${AppConfig.apiUrl}$path');
    final token = await _authRepository.getIdToken();

    final request = http.MultipartRequest('POST', uri)
      ..files.add(await http.MultipartFile.fromPath(fieldName, filePath))
      ..headers['Accept'] = 'application/json';

    if (token != null) {
      request.headers['Authorization'] = 'Bearer $token';
    }

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.body.isEmpty) return {};
      final decoded = json.decode(response.body);
      if (decoded is Map<String, dynamic>) return decoded;
      throw ApiException(response.statusCode, 'Expected a JSON object');
    }

    throw ApiException(
      response.statusCode,
      _extractMessage(response.body),
    );
  }

  // -------------------------------------------------------------------------
  // Internals
  // -------------------------------------------------------------------------

  Future<http.Response> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final uri = Uri.parse('${AppConfig.apiUrl}$path');
    final headers = await _buildHeaders();

    late final http.Response response;
    switch (method) {
      case 'GET':
        response = await _httpClient.get(uri, headers: headers);
        break;
      case 'POST':
        response = await _httpClient.post(
          uri,
          headers: headers,
          body: body != null ? json.encode(body) : null,
        );
        break;
      case 'PATCH':
        response = await _httpClient.patch(
          uri,
          headers: headers,
          body: body != null ? json.encode(body) : null,
        );
        break;
      case 'PUT':
        response = await _httpClient.put(
          uri,
          headers: headers,
          body: body != null ? json.encode(body) : null,
        );
        break;
      case 'DELETE':
        response = await _httpClient.delete(uri, headers: headers);
        break;
      default:
        throw ArgumentError('Unsupported HTTP method: $method');
    }

    return response;
  }

  Future<Map<String, String>> _buildHeaders() async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };

    final token = await _authRepository.getIdToken();
    if (token != null) {
      headers['Authorization'] = 'Bearer $token';
    }

    return headers;
  }

  Map<String, dynamic> _decodeResponse(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.body.isEmpty) return {};
      final decoded = json.decode(response.body);
      if (decoded is Map<String, dynamic>) return decoded;
      throw ApiException(response.statusCode, 'Expected a JSON object');
    }

    throw ApiException(
      response.statusCode,
      _extractMessage(response.body),
    );
  }

  String _extractMessage(String body) {
    try {
      final decoded = json.decode(body);
      if (decoded is Map<String, dynamic>) {
        return decoded['message']?.toString() ??
            decoded['detail']?.toString() ??
            'Unknown error';
      }
    } catch (_) {}
    return body.isNotEmpty ? body : 'Unknown error';
  }

  /// Release the underlying HTTP client.
  void dispose() {
    _httpClient.close();
  }
}
