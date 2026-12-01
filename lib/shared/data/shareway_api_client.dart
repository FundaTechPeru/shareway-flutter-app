import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

class ShareWayApiException implements Exception {
  const ShareWayApiException(
    this.statusCode,
    this.message, {
    this.code,
    this.challengeId,
    this.purpose,
    this.maskedEmail,
    this.remainingAttempts,
    this.expiresIn,
    this.resendAvailableIn,
    this.retryAfter,
  });

  /// Builds the exception from the gateway error body
  /// `{status, error, message, path, code, remainingAttempts?, challengeId?,
  /// purpose?, maskedEmail?, expiresIn?, resendAvailableIn?}` and the
  /// `Retry-After` header.
  factory ShareWayApiException.fromResponse(
    int statusCode,
    String message,
    Object? body, {
    String? retryAfterHeader,
  }) {
    final map = body is Map<String, dynamic> ? body : const <String, dynamic>{};
    return ShareWayApiException(
      statusCode,
      message,
      code: _optionalString(map['code']),
      challengeId: _optionalString(map['challengeId']),
      purpose: _optionalString(map['purpose']),
      maskedEmail: _optionalString(map['maskedEmail']),
      remainingAttempts: _optionalInt(map['remainingAttempts']),
      expiresIn: _optionalInt(map['expiresIn']),
      resendAvailableIn: _optionalInt(map['resendAvailableIn']),
      retryAfter: int.tryParse(retryAfterHeader?.trim() ?? ''),
    );
  }

  final int statusCode;
  final String message;

  /// Machine-readable error code (e.g. `INVALID_CODE`, `EMAIL_NOT_VERIFIED`).
  final String? code;
  final String? challengeId;
  final String? purpose;
  final String? maskedEmail;
  final int? remainingAttempts;

  /// Seconds until the challenge expires.
  final int? expiresIn;

  /// Seconds until a new code can be requested.
  final int? resendAvailableIn;

  /// Seconds from the `Retry-After` header.
  final int? retryAfter;

  @override
  String toString() => message;
}

String? _optionalString(Object? value) =>
    value is String && value.trim().isNotEmpty ? value : null;

int? _optionalInt(Object? value) => switch (value) {
  final int number => number,
  final num number => number.round(),
  final String text => int.tryParse(text),
  _ => null,
};

/// Successful response that callers need to tell apart by status code
/// (e.g. login `200` vs `202`).
class ShareWayResponse {
  const ShareWayResponse(this.statusCode, this.body);

  final int statusCode;
  final Map<String, dynamic> body;
}

class ShareWayApiClient {
  ShareWayApiClient({String baseUrl = defaultBaseUrl, http.Client? client})
    : _baseUri = _normalizeBaseUrl(baseUrl),
      _client = client ?? http.Client();

  /// Gateway URL, overridable with `--dart-define=SHAREWAY_API_BASE_URL=...`.
  static const String defaultBaseUrl = String.fromEnvironment(
    'SHAREWAY_API_BASE_URL',
    defaultValue: 'https://shareway-api-gateway.onrender.com',
  );

  final Uri _baseUri;
  final http.Client _client;
  String? bearerToken;

  /// Called when an authenticated request is rejected with `401`, so the
  /// session can be closed. Public auth routes never trigger it.
  void Function()? onUnauthorized;

  static Uri _normalizeBaseUrl(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(value, 'baseUrl', 'Must not be empty.');
    }
    final normalized = trimmed.endsWith('/') ? trimmed : '$trimmed/';
    final uri = Uri.parse(normalized);
    if (!uri.hasAuthority || !uri.hasScheme) {
      throw ArgumentError.value(value, 'baseUrl', 'Must be an absolute URL.');
    }
    return uri;
  }

  Future<Map<String, dynamic>> getMap(String path) async =>
      _expectMap(await _send('GET', path));

  Future<List<dynamic>> getList(String path) async =>
      _expectList(await _send('GET', path));

  Future<Map<String, dynamic>> postMap(
    String path,
    Map<String, Object?> body, {
    bool authenticated = true,
    Map<String, String> headers = const {},
  }) async => _expectMap(
    await _send(
      'POST',
      path,
      body: body,
      authenticated: authenticated,
      headers: headers,
    ),
  );

  Future<List<dynamic>> postList(
    String path,
    Map<String, Object?> body,
  ) async => _expectList(await _send('POST', path, body: body));

  Future<void> delete(String path) async {
    await _send('DELETE', path);
  }

  Future<Map<String, dynamic>> putMap(
    String path,
    Map<String, Object?> body,
  ) async => _expectMap(await _send('PUT', path, body: body));

  Future<Map<String, dynamic>> patchMap(
    String path,
    Map<String, Object?> body,
  ) async => _expectMap(await _send('PATCH', path, body: body));

  Future<Map<String, dynamic>> uploadFile({
    required String path,
    required String fieldName,
    required String filename,
    required List<int> bytes,
    required String mimeType,
  }) async {
    final request = http.MultipartRequest('POST', _uri(path))
      ..headers['Accept'] = 'application/json';
    final token = bearerToken;
    if (token != null && token.isNotEmpty) {
      request.headers['Authorization'] = 'Bearer $token';
    }
    request.files.add(
      http.MultipartFile.fromBytes(
        fieldName,
        bytes,
        filename: filename,
        contentType: MediaType.parse(mimeType),
      ),
    );
    final streamed = await _client
        .send(request)
        .timeout(const Duration(seconds: 25));
    final response = await http.Response.fromStream(streamed);
    return _expectMap(_handle(response, authenticated: true));
  }

  /// POST to a public auth route (login, register, codes): no token is sent
  /// and a `401` never closes the session. Exposes the status code so callers
  /// can tell `200` from `202`.
  Future<ShareWayResponse> postPublic(
    String path,
    Map<String, Object?> body,
  ) async {
    final response = await _execute(
      'POST',
      path,
      body: body,
      authenticated: false,
    );
    return ShareWayResponse(
      response.statusCode,
      _expectMap(_handle(response, authenticated: false)),
    );
  }

  Future<dynamic> _send(
    String method,
    String path, {
    Map<String, Object?>? body,
    bool authenticated = true,
    Map<String, String> headers = const {},
  }) async {
    final response = await _execute(
      method,
      path,
      body: body,
      authenticated: authenticated,
      headers: headers,
    );
    return _handle(response, authenticated: authenticated);
  }

  Future<http.Response> _execute(
    String method,
    String path, {
    Map<String, Object?>? body,
    bool authenticated = true,
    Map<String, String> headers = const {},
  }) async {
    final requestHeaders = <String, String>{
      'Accept': 'application/json',
      ...headers,
    };
    if (body != null) requestHeaders['Content-Type'] = 'application/json';
    final token = bearerToken;
    if (authenticated && token != null && token.isNotEmpty) {
      requestHeaders['Authorization'] = 'Bearer $token';
    }

    final request = http.Request(method, _uri(path))
      ..headers.addAll(requestHeaders);
    if (body != null) request.body = jsonEncode(body);
    final streamed = await _client
        .send(request)
        .timeout(const Duration(seconds: 25));
    return http.Response.fromStream(streamed);
  }

  dynamic _handle(http.Response response, {required bool authenticated}) {
    final decoded = _decode(response);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final token = bearerToken;
      if (response.statusCode == 401 &&
          authenticated &&
          token != null &&
          token.isNotEmpty) {
        onUnauthorized?.call();
      }
      throw ShareWayApiException.fromResponse(
        response.statusCode,
        _errorMessage(decoded, response.statusCode),
        decoded,
        retryAfterHeader: response.headers['retry-after'],
      );
    }
    return decoded;
  }

  Uri _uri(String path) =>
      _baseUri.resolve(path.startsWith('/') ? path.substring(1) : path);

  dynamic _decode(http.Response response) {
    if (response.bodyBytes.isEmpty) return <String, dynamic>{};
    try {
      return jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      return <String, dynamic>{
        'message': response.statusCode >= 400
            ? 'El servicio no está disponible temporalmente. Inténtalo nuevamente.'
            : 'El servidor devolvió una respuesta inesperada.',
      };
    }
  }

  String _errorMessage(dynamic body, int statusCode) {
    if (body is Map<String, dynamic>) {
      final message = body['message'] ?? body['error'];
      if (message is String && message.trim().isNotEmpty) return message;
    }
    return 'El servidor respondió con el estado $statusCode.';
  }

  Map<String, dynamic> _expectMap(dynamic body) {
    if (body is Map<String, dynamic>) return body;
    throw const ShareWayApiException(
      502,
      'El servidor devolvió un formato de respuesta inesperado.',
    );
  }

  List<dynamic> _expectList(dynamic body) {
    if (body is List<dynamic>) return body;
    throw const ShareWayApiException(
      502,
      'El servidor devolvió un formato de lista inesperado.',
    );
  }

  void close() => _client.close();
}
