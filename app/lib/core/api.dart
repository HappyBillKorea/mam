import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:mam/core/models.dart';

const _builtUrl = String.fromEnvironment('API_URL', defaultValue: kReleaseMode ? '' : 'http://localhost:8787');

/// 빌드할 때 --dart-define=API_URL=https://... 로 정한다. 웹에서는 정하지 않으면 지금 접속한 서버를 쓴다.
final String apiUrl = _builtUrl.isEmpty && kIsWeb ? Uri.base.origin : _builtUrl;

class ApiException implements Exception {
  const new(this.message, {this.status = 0});
  final String message;

  /// 0이면 서버에 닿지 못했다.
  final int status;
  bool get offline => status == 0 || status >= 500;
  bool get signedOut => status == 401;
  @override
  String toString() => message;
}

class Api {
  new({http.Client? client, this.token, String? baseUrl})
    : baseUrl = baseUrl ?? apiUrl,
      _http = client ?? http.Client();

  final http.Client _http;
  final String baseUrl;
  String? token;

  Map<String, String> get headers => {if (token != null) 'authorization': 'Bearer $token'};
  String photoUrl(String id) => '$baseUrl/api/photos/$id';

  Future<Json> get(String path) => _send('GET', path);
  Future<Json> post(String path, [Json body = const {}]) => _send('POST', path, body: body);
  Future<Json> put(String path, Json body) => _send('PUT', path, body: body);
  Future<Json> delete(String path) => _send('DELETE', path);

  Future<Json> uploadPhoto(Uint8List bytes, {required String caption, required String year}) =>
      _send('POST', '/api/care/photos?${Uri(queryParameters: {'caption': caption, 'year': year}).query}', bytes: bytes);

  Future<Json> _send(String method, String path, {Json? body, Uint8List? bytes}) async {
    final http.Response res;
    try {
      final req = http.Request(method, Uri.parse('$baseUrl$path'))..headers.addAll(headers);
      if (bytes != null) {
        req.bodyBytes = bytes;
        req.headers['content-type'] = 'application/octet-stream';
      } else if (body != null) {
        req.bodyBytes = utf8.encode(jsonEncode(body));
        req.headers['content-type'] = 'application/json';
      }
      final limit = Duration(seconds: bytes == null ? 15 : 90);
      res = await http.Response.fromStream(await _http.send(req).timeout(limit)).timeout(limit);
    } on Exception {
      throw const ApiException('인터넷에 연결되지 않았어요. 잠시 뒤 다시 해 주세요.');
    }
    Json json;
    try {
      json = jsonDecode(utf8.decode(res.bodyBytes)) as Json;
    } on Object {
      throw ApiException('잠시 문제가 생겼어요. 다시 해 주세요.', status: res.statusCode < 400 ? 502 : res.statusCode);
    }
    if (res.statusCode >= 400) {
      throw ApiException(json['error'] as String? ?? '다시 해 주세요.', status: res.statusCode);
    }
    return json;
  }
}
