/// HTTP client for Dramatix API with JWT authentication.
///
/// Wraps the Dart `http` package to provide typed GET/POST/PATCH/DELETE
/// methods that automatically attach the Firebase JWT Authorization header
/// and handle JSON serialization/deserialization.
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

import 'package:dramatix/core/constants/app_config.dart';
import 'package:dramatix/features/auth/data/auth_service.dart';

/// Raised when the API returns a non-2xx status code.
class ApiException implements Exception {
  final int statusCode;
  final String message;

  const ApiException(this.statusCode, this.message);

  @override
  String toString() => 'ApiException($statusCode): $message';
}

/// Authenticated HTTP client for the Dramatix API.
///
/// Usage:
/// ```dart
/// final client = ApiClient(authService: myAuthService);
/// final data = await client.get('/users/me');
/// ```
class ApiClient {
  ApiClient({required AuthService authService})
      : _authService = authService,
        _httpClient = http.Client();

  final AuthService _authService;
  final http.Client _httpClient;

  // -------------------------------------------------------------------------
  // Public HTTP methods
  // -------------------------------------------------------------------------

  /// Send a GET request to [path] (appended to the API base URL).
  ///
  /// Returns the decoded JSON body as a `Map<String, dynamic>`.
  /// Throws [ApiException] on non-2xx responses.
  Future<Map<String, dynamic>> get(String path) async {
    return _request('GET', path);
  }

  /// Send a POST request with [body] as the JSON payload.
  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    return _request('POST', path, body: body);
  }

  /// Send a PATCH request with [body] as the JSON payload.
  Future<Map<String, dynamic>> patch(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    return _request('PATCH', path, body: body);
  }

  /// Send a PUT request with [body] as the JSON payload.
  Future<Map<String, dynamic>> put(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    return _request('PUT', path, body: body);
  }

  /// Send a DELETE request.
  Future<Map<String, dynamic>> delete(String path) async {
    return _request('DELETE', path);
  }

  /// Close the underlying HTTP client.
  void dispose() {
    _httpClient.close();
  }

  // -------------------------------------------------------------------------
  // Internal
  // -------------------------------------------------------------------------

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final url = Uri.parse('${AppConfig.apiUrl}$path');
    final token = await _authService.getIdToken();
    if (token == null) {
      throw const ApiException(401, 'Not authenticated');
    }

    final headers = {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };

    final encodedBody = body != null ? jsonEncode(body) : null;

    late final http.Response response;
    switch (method) {
      case 'GET':
        response = await _httpClient
            .get(url, headers: headers)
            .timeout(AppConfig.requestTimeout);
      case 'POST':
        response = await _httpClient
            .post(url, headers: headers, body: encodedBody)
            .timeout(AppConfig.requestTimeout);
      case 'PATCH':
        response = await _httpClient
            .patch(url, headers: headers, body: encodedBody)
            .timeout(AppConfig.requestTimeout);
      case 'PUT':
        response = await _httpClient
            .put(url, headers: headers, body: encodedBody)
            .timeout(AppConfig.requestTimeout);
      case 'DELETE':
        response = await _httpClient
            .delete(url, headers: headers)
            .timeout(AppConfig.requestTimeout);
      default:
        throw ArgumentError('Unsupported HTTP method: $method');
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.body.isEmpty) return {};
      final decoded = jsonDecode(response.body);
      return decoded is Map<String, dynamic> ? decoded : {};
    }

    throw ApiException(
      response.statusCode,
      _extractErrorMessage(response.body),
    );
  }

  /// Try to extract a human-readable error message from the response body.
  String _extractErrorMessage(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map && decoded.containsKey('detail')) {
        return decoded['detail'].toString();
      }
      return body;
    } catch (_) {
      return body.isNotEmpty ? body : 'Unknown error';
    }
  }
}
