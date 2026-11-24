import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

/// Laravel API. Override with: flutter run --dart-define=API_URL=https://api.example.com/api
/// Default targets the Android emulator's alias for the host machine.
const apiUrl = String.fromEnvironment('API_URL', defaultValue: 'http://10.0.2.2:8000/api');

class ApiException implements Exception {
  ApiException(this.message, [this.status]);
  final String message;
  final int? status;
  @override
  String toString() => message;
}

class Api {
  Api(this.tokenProvider);
  final String? Function() tokenProvider;

  Map<String, String> get _headers {
    final t = tokenProvider();
    return {'Accept': 'application/json', if (t != null) 'Authorization': 'Bearer $t'};
  }

  Future<Map<String, dynamic>> get(String path) async => _decode(await http.get(Uri.parse('$apiUrl/$path'), headers: _headers));

  Future<Map<String, dynamic>> post(String path, [Map<String, dynamic>? body]) async =>
      _decode(await http.post(Uri.parse('$apiUrl/$path'), headers: {..._headers, 'Content-Type': 'application/json'}, body: jsonEncode(body ?? {})));

  Future<Map<String, dynamic>> patch(String path, Map<String, dynamic> body) async =>
      _decode(await http.patch(Uri.parse('$apiUrl/$path'), headers: {..._headers, 'Content-Type': 'application/json'}, body: jsonEncode(body)));

  Future<Map<String, dynamic>> upload(String path, {required String field, required File file, Map<String, String> fields = const {}}) async {
    final req = http.MultipartRequest('POST', Uri.parse('$apiUrl/$path'))
      ..headers.addAll(_headers)
      ..fields.addAll(fields)
      ..files.add(await http.MultipartFile.fromPath(field, file.path));
    return _decode(await http.Response.fromStream(await req.send()));
  }

  Map<String, dynamic> _decode(http.Response r) {
    Map<String, dynamic> body = {};
    try {
      final d = jsonDecode(r.body);
      if (d is Map<String, dynamic>) body = d;
    } catch (_) {}
    if (r.statusCode >= 200 && r.statusCode < 300) return body;
    final errors = body['errors'];
    if (errors is Map && errors.isNotEmpty) {
      final first = errors.values.first;
      throw ApiException(first is List && first.isNotEmpty ? '${first.first}' : '$first', r.statusCode);
    }
    throw ApiException('${body['message'] ?? 'Request failed (${r.statusCode})'}', r.statusCode);
  }
}
