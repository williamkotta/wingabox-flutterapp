import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'i18n.dart';

/// Laravel API base URL, picked the same way as the web frontend's:
///   - debug builds talk to the backend on the developer's machine (the web gets this from the
///     `ng serve` proxy to 127.0.0.1:8000): 10.0.2.2 from the Android emulator, localhost elsewhere;
///   - release builds talk to the live WingaBox server.
/// Overrides:
///   Build time:  flutter run --dart-define=API_URL=http://192.168.1.198:8000/api  (a phone on the Wi-Fi;
///                start the backend with `php artisan serve --host=0.0.0.0` so the phone can reach it)
///   Run time:    long-press the logo on the sign-in screen to point the app at another server.
const productionApiUrl = 'https://vehicle.mogafinance.co.tz/api';
const _apiUrlOverride = String.fromEnvironment('API_URL');

/// The backend on the developer's machine, as this device sees it.
String get localApiUrl {
  if (!kIsWeb && Platform.isAndroid) return 'http://10.0.2.2:8000/api';
  return 'http://localhost:8000/api';
}

final String defaultApiUrl = _apiUrlOverride.isNotEmpty
    ? _apiUrlOverride
    : kReleaseMode
    ? productionApiUrl
    : localApiUrl;

/// File URLs from the API are built from the backend's APP_URL, which in development is
/// http://localhost:8000: unreachable from a phone. Point those at the server the app uses.
String? mediaUrl(Object? url) {
  final u = Uri.tryParse('${url ?? ''}');
  if (u == null || !u.hasScheme) return null;
  if (!const {'localhost', '127.0.0.1', '0.0.0.0'}.contains(u.host)) return u.toString();
  final api = Uri.parse(Api.baseUrl);
  return u.replace(scheme: api.scheme, host: api.host, port: api.hasPort ? api.port : null).toString();
}

class ApiException implements Exception {
  ApiException(this.message, [this.status]);
  final String message;
  final int? status;
  @override
  String toString() => message;
}

class Api {
  Api(this.tokenProvider, {this.onUnauthorized});
  final String? Function() tokenProvider;
  final void Function()? onUnauthorized;

  static const _timeout = Duration(seconds: 25);
  static const _uploadTimeout = Duration(minutes: 3);
  static const _prefKey = 'api_url';
  static String baseUrl = defaultApiUrl;

  static Future<void> loadBaseUrl([SharedPreferences? prefs]) async {
    prefs ??= await SharedPreferences.getInstance();
    baseUrl = prefs.getString(_prefKey) ?? defaultApiUrl;
  }

  /// Saves a server override; null or empty goes back to the built-in address.
  static Future<void> setBaseUrl(String? url) async {
    final prefs = await SharedPreferences.getInstance();
    final clean = (url ?? '').trim().replaceAll(RegExp(r'/+$'), '');
    if (clean.isEmpty || clean == defaultApiUrl) {
      await prefs.remove(_prefKey);
      baseUrl = defaultApiUrl;
    } else {
      await prefs.setString(_prefKey, clean);
      baseUrl = clean;
    }
  }

  /// Checks that [baseUrl] is a WingaBox API: null when it is, otherwise what went wrong.
  /// The unauthenticated /auth/me answers 401 with Laravel's JSON, so any other web server
  /// (a CapRover "nothing deployed here" page, a wrong port) is told apart from the real API.
  static Future<String?> checkConnection() async {
    try {
      final r = await http
          .get(Uri.parse('$baseUrl/auth/me'), headers: {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 10));
      final looksLikeApi = r.statusCode == 401 && (r.headers['content-type'] ?? '').contains('json');
      return looksLikeApi ? null : t('That address answers, but it is not the WingaBox API.');
    } on TimeoutException {
      return t('WingaBox is taking too long to answer. Try again.');
    } catch (_) {
      return t('Cannot reach WingaBox. Check your connection.');
    }
  }

  Uri _uri(String path) => Uri.parse('$baseUrl/$path');

  Map<String, String> get _headers {
    final t = tokenProvider();
    return {'Accept': 'application/json', 'User-Agent': 'WingaBox App (Android)', if (t != null) 'Authorization': 'Bearer $t'};
  }

  Map<String, String> get _jsonHeaders => {..._headers, 'Content-Type': 'application/json'};

  Future<Map<String, dynamic>> get(String path) => _send(() => http.get(_uri(path), headers: _headers));

  Future<Map<String, dynamic>> post(String path, [Map<String, dynamic>? body]) =>
      _send(() => http.post(_uri(path), headers: _jsonHeaders, body: jsonEncode(body ?? {})));

  Future<Map<String, dynamic>> patch(String path, Map<String, dynamic> body) =>
      _send(() => http.patch(_uri(path), headers: _jsonHeaders, body: jsonEncode(body)));

  Future<Map<String, dynamic>> delete(String path) => _send(() => http.delete(_uri(path), headers: _headers));

  Future<Map<String, dynamic>> upload(String path, {required String field, required File file, Map<String, String> fields = const {}}) =>
      _send(() async {
        final req = http.MultipartRequest('POST', _uri(path))
          ..headers.addAll(_headers)
          ..fields.addAll(fields)
          ..files.add(await http.MultipartFile.fromPath(field, file.path));
        return http.Response.fromStream(await req.send());
      }, _uploadTimeout);

  Future<Map<String, dynamic>> _send(Future<http.Response> Function() request, [Duration timeout = _timeout]) async {
    final http.Response r;
    try {
      r = await request().timeout(timeout);
    } on TimeoutException {
      throw ApiException(t('WingaBox is taking too long to answer. Try again.'));
    } on SocketException {
      throw ApiException(t('Cannot reach WingaBox. Check your connection.'));
    } on http.ClientException {
      throw ApiException(t('Cannot reach WingaBox. Check your connection.'));
    } on HandshakeException {
      throw ApiException(t('Cannot reach WingaBox. Check your connection.'));
    }
    return _decode(r);
  }

  Map<String, dynamic> _decode(http.Response r) {
    Map<String, dynamic> body = {};
    try {
      final d = jsonDecode(utf8.decode(r.bodyBytes));
      if (d is Map<String, dynamic>) body = d;
    } catch (_) {}
    if (r.statusCode >= 200 && r.statusCode < 300) return body;
    if (r.statusCode == 401 && tokenProvider() != null) onUnauthorized?.call();
    // Laravel validation: {"errors": {"field": ["message"]}}. Messages are English keys, so translate them.
    final errors = body['errors'];
    if (errors is Map && errors.isNotEmpty) {
      final first = errors.values.first;
      throw ApiException(t(first is List && first.isNotEmpty ? '${first.first}' : '$first'), r.statusCode);
    }
    if (r.statusCode == 429) throw ApiException(t('Too many attempts. Please wait a minute and try again.'), r.statusCode);
    throw ApiException(t('${body['message'] ?? 'Request failed (${r.statusCode})'}'), r.statusCode);
  }
}
