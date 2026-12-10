import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import '../config.dart';

class ApiException implements Exception {
  final int status;
  final String code;
  final String message;
  final dynamic details;
  ApiException(this.status, this.code, this.message, [this.details]);
  @override
  String toString() => message;
}

class Session {
  final int id;
  final String name;
  final String role;
  final Set<String> permissions;

  /// Branches the user may work with: {id, branch, company_id, company}.
  final List<Map> branches;
  Session(this.id, this.name, this.role, this.permissions, {this.branches = const []});

  /// Where the user works, for headings; null when no branches are set up.
  String? get orgLabel {
    if (branches.isEmpty) return null;
    if (branches.length == 1) return "${branches.first['company']} - ${branches.first['branch']}";
    final companies = {for (final b in branches) "${b['company']}"};
    return companies.length == 1 ? "${companies.first} - all branches" : "All companies";
  }

  bool can(String permission) => permissions.contains(permission);
}

/// REST client for appi/v1. The server decides what the user may do; the
/// permissions held here only decide what the UI offers.
class ApiClient {
  ApiClient._();
  static final ApiClient instance = ApiClient._();

  static const _storage = FlutterSecureStorage();
  static const _tokenKey = 'ehms_token';

  String? _token;
  Session? session;
  http.Client _http = http.Client();

  void useHttpClient(http.Client c) => _http = c;

  String get base => "${Globals.server}v1/index.php";

  Future<String?> token() async => _token ??= await _storage.read(key: _tokenKey);

  Future<void> _setToken(String? t) async {
    _token = t;
    if (t == null) {
      await _storage.delete(key: _tokenKey);
      session = null;
    } else {
      await _storage.write(key: _tokenKey, value: t);
    }
  }

  static String newIdempotencyKey() => const Uuid().v4();

  Future<dynamic> request(String method, String path,
      {Map<String, dynamic>? body,
      Map<String, String>? query,
      String? idempotencyKey,
      bool auth = true}) async {
    final uri = Uri.parse("$base$path").replace(queryParameters: query);
    final headers = <String, String>{
      "Accept": "application/json",
      if (body != null) "Content-Type": "application/json",
      if (idempotencyKey != null) "Idempotency-Key": idempotencyKey,
    };
    if (auth) {
      final t = await token();
      if (t == null) throw ApiException(401, "unauthenticated", "Please log in");
      headers["Authorization"] = "Bearer $t";
    }
    final http.Response r;
    try {
      final enc = body == null ? null : jsonEncode(body);
      switch (method) {
        case "GET":
          r = await _http.get(uri, headers: headers);
          break;
        case "PUT":
          r = await _http.put(uri, headers: headers, body: enc ?? "{}");
          break;
        case "PATCH":
          r = await _http.patch(uri, headers: headers, body: enc ?? "{}");
          break;
        case "POST":
          r = await _http.post(uri, headers: headers, body: enc ?? "{}");
          break;
        default:
          throw ArgumentError(method);
      }
    } on ArgumentError {
      rethrow;
    } catch (_) {
      throw ApiException(0, "network", "Cannot reach the server");
    }
    dynamic data;
    try {
      data = r.body.isEmpty ? null : jsonDecode(r.body);
    } catch (_) {
      data = null;
    }
    if (r.statusCode >= 200 && r.statusCode < 300) return data;
    if (r.statusCode == 401 && auth) await _setToken(null);
    final err = data is Map ? data["error"] : null;
    throw ApiException(
        r.statusCode,
        err is Map ? "${err["code"]}" : "error",
        err is Map ? "${err["message"]}" : "Request failed (${r.statusCode})",
        err is Map ? err["details"] : null);
  }

  /// Authenticated file download (report exports). Throws ApiException with the server's message.
  Future<List<int>> download(String path, Map<String, String> query) async {
    final t = await token();
    if (t == null) throw ApiException(401, "unauthenticated", "Please log in");
    final http.Response r;
    try {
      r = await _http.get(Uri.parse("$base$path").replace(queryParameters: query), headers: {"Authorization": "Bearer $t"});
    } catch (_) {
      throw ApiException(0, "network", "Cannot reach the server");
    }
    if (r.statusCode == 200) return r.bodyBytes;
    String m = "Download failed (${r.statusCode})";
    try {
      m = "${jsonDecode(r.body)["error"]["message"]}";
    } catch (_) {}
    throw ApiException(r.statusCode, "download", m);
  }

  /// Authenticated binary GET (images). Returns null when there is none.
  Future<List<int>?> bytes(String path) async {
    final t = await token();
    if (t == null) return null;
    try {
      final r = await _http.get(Uri.parse("$base$path"), headers: {"Authorization": "Bearer $t"});
      return r.statusCode == 200 ? r.bodyBytes : null;
    } catch (_) {
      return null;
    }
  }

  Future<Session> login(String identifier, String password) async {
    final r = await request("POST", "/v1/auth/login",
        body: {"identifier": identifier, "password": password}, auth: false);
    await _setToken("${r["data"]["token"]}");
    return await loadSession();
  }

  /// Returns null when there is no valid token.
  Future<Session?> restore() async {
    if (await token() == null) return null;
    try {
      return await loadSession();
    } on ApiException catch (e) {
      if (e.status == 401) return null;
      rethrow;
    }
  }

  Future<Session> loadSession() async {
    final d = (await request("GET", "/v1/me"))["data"] as Map;
    final u = d;
    final perms = <String>{};
    final p = d["permissions"];
    if (p is List) perms.addAll(p.map((e) => "$e"));
    if (p is Map) {
      p.forEach((k, v) {
        if (v is List) perms.addAll(v.map((e) => "$k.$e"));
      });
    }
    return session = Session(
        int.tryParse("${u["id"]}") ?? 0,
        "${u["name"] ?? u["names"] ?? ""}", "${u["role"] ?? ""}", perms,
        branches: [for (final b in (u["branches"] as List? ?? const [])) b as Map]);
  }

  Future<void> logout() async {
    try {
      await request("POST", "/v1/auth/logout");
    } catch (_) {}
    await _setToken(null);
  }
}
