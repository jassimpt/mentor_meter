import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:web_scoket/core/constants/api_constants.dart';

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

/// Next.js API client. All protected calls share one session and refresh flow.
class ApiClient extends ChangeNotifier {
  ApiClient({http.Client? client, String baseUrl = ApiConstants.baseUrl})
      : _client = client ?? http.Client(),
        _baseUrl = baseUrl.replaceFirst(RegExp(r'/+$'), '');

  static final ApiClient instance = ApiClient();
  static const sessionKey = 'mentormeter_api_session';
  final http.Client _client;
  final String _baseUrl;
  SharedPreferences? _preferences;
  Future<void>? _initialization;
  Future<void>? _refreshing;
  String? _accessToken;
  String? _refreshToken;
  int _sessionVersion = 0;

  bool get hasSession => _accessToken != null && _refreshToken != null;
  int get sessionVersion => _sessionVersion;

  Future<void> initialize() => _initialization ??= _loadSession();

  Future<void> _loadSession() async {
    _preferences = await SharedPreferences.getInstance();
    final stored = _preferences!.getString(sessionKey);
    if (stored == null) return;
    try {
      final data = jsonDecode(stored) as Map<String, dynamic>;
      _readTokens(data);
    } catch (_) {
      _accessToken = null;
      _refreshToken = null;
      await _preferences!.remove(sessionKey);
    }
  }

  void _readTokens(Map<String, dynamic> data) {
    final access = data['access_token'];
    final refresh = data['refresh_token'];
    if (access is! String ||
        access.isEmpty ||
        refresh is! String ||
        refresh.isEmpty) {
      throw const ApiException('The server returned an invalid session.');
    }
    _accessToken = access;
    _refreshToken = refresh;
  }

  Future<void> setSession(Map<String, dynamic> tokens) async {
    await initialize();
    _readTokens(tokens);
    _sessionVersion++;
    await _persistTokens();
    notifyListeners();
  }

  Future<void> _persistTokens() async {
    final saved = await _preferences!.setString(
        sessionKey,
        jsonEncode({
          'access_token': _accessToken,
          'refresh_token': _refreshToken,
        }));
    if (!saved) {
      throw const ApiException(
          'Unable to save your session. Please try again.');
    }
  }

  Future<void> clearSession() async {
    await initialize();
    _sessionVersion++;
    _accessToken = null;
    _refreshToken = null;
    notifyListeners();
    await _preferences!.remove(sessionKey);
  }

  Future<dynamic> get(String path) => request('GET', path);
  Future<dynamic> post(String path, Map<String, dynamic> body,
          {bool authenticated = true}) =>
      request('POST', path, body: body, authenticated: authenticated);
  Future<dynamic> put(String path, Map<String, dynamic> body) =>
      request('PUT', path, body: body);
  Future<dynamic> patch(String path, Map<String, dynamic> body) =>
      request('PATCH', path, body: body);
  Future<dynamic> delete(String path) => request('DELETE', path);

  Future<dynamic> request(String method, String path,
      {Map<String, dynamic>? body, bool authenticated = true}) async {
    await initialize();
    if (authenticated && !hasSession) {
      throw const ApiException('Please sign in to continue.', statusCode: 401);
    }
    final version = _sessionVersion;
    final sentToken = _accessToken;
    var response = await _send(method, path, body,
        token: authenticated ? sentToken : null);
    _checkSession(version, authenticated);
    if (authenticated && response.statusCode == 401) {
      // A concurrent request may have already refreshed this token.
      if (_accessToken == sentToken) await _refresh();
      _checkSession(version, true);
      response = await _send(method, path, body, token: _accessToken);
      _checkSession(version, true);
      if (response.statusCode == 401) await clearSession();
    }
    return _decode(response);
  }

  void _checkSession(int version, bool authenticated) {
    if (authenticated && version != _sessionVersion) {
      throw const ApiException('Your session changed. Please sign in again.',
          statusCode: 401);
    }
  }

  Future<http.Response> _send(
      String method, String path, Map<String, dynamic>? body,
      {String? token}) async {
    final request = http.Request(method, Uri.parse('$_baseUrl$path'));
    request.headers['Content-Type'] = 'application/json';
    request.headers['Accept'] = 'application/json';
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    if (body != null) request.body = jsonEncode(body);
    try {
      return await (() async {
        final response = await _client.send(request);
        return http.Response.fromStream(response);
      })()
          .timeout(const Duration(seconds: 30));
    } on TimeoutException {
      throw const ApiException('The request timed out. Please try again.');
    } on http.ClientException {
      throw const ApiException(
          'Unable to connect. Check your internet connection.');
    }
  }

  Future<void> _refresh() async {
    if (_refreshing != null) return _refreshing!;
    final refresh = _performRefresh();
    _refreshing = refresh;
    try {
      await refresh;
    } finally {
      if (identical(_refreshing, refresh)) _refreshing = null;
    }
  }

  Future<void> _performRefresh() async {
    final version = _sessionVersion;
    final response = await _send('POST', '/api/auth/refresh', {
      'refresh_token': _refreshToken,
    });
    _checkSession(version, true);
    if (response.statusCode == 401 || response.statusCode == 403) {
      await clearSession();
      throw const ApiException('Session expired. Please sign in again.',
          statusCode: 401);
    }
    // Network/server errors preserve the session so the user can retry.
    final data = _decode(response);
    if (data is! Map<String, dynamic>) {
      throw const ApiException('The server returned an invalid session.');
    }
    _readTokens(data);
    await _persistTokens();
  }

  dynamic _decode(http.Response response) {
    dynamic data;
    if (response.body.isNotEmpty) {
      try {
        data = jsonDecode(utf8.decode(response.bodyBytes));
      } on FormatException {
        throw ApiException(
            'The server returned an unexpected response. Please try again.',
            statusCode: response.statusCode);
      }
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final detail = data is Map ? data['detail'] ?? data['message'] : null;
      throw ApiException(
          detail is String
              ? detail
              : 'Request failed (${response.statusCode}). Please try again.',
          statusCode: response.statusCode);
    }
    return data;
  }

  @override
  void dispose() {
    _client.close();
    super.dispose();
  }
}
