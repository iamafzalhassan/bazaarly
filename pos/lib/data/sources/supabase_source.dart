import 'dart:convert';

import 'package:http/http.dart' as http;

class SupabaseException implements Exception {
  final int statusCode;

  final String message;

  const SupabaseException(this.statusCode, this.message);

  @override
  String toString() => 'SupabaseException($statusCode, $message)';
}

class SupabaseSession {
  final int expiresAt;

  final String accessToken;
  final String email;
  final String refreshToken;

  const SupabaseSession({required this.expiresAt, required this.accessToken, required this.email, required this.refreshToken});

  factory SupabaseSession.fromJson(Map<String, dynamic> json) =>
      SupabaseSession(expiresAt: json['expiresAt'] as int? ?? 0, accessToken: json['accessToken'] as String? ?? '', email: json['email'] as String? ?? '', refreshToken: json['refreshToken'] as String? ?? '');

  bool get isExpiring => DateTime.now().millisecondsSinceEpoch > expiresAt - 60000;

  Map<String, dynamic> toJson() => <String, dynamic>{'expiresAt': expiresAt, 'accessToken': accessToken, 'email': email, 'refreshToken': refreshToken};
}

class SupabaseSource {
  static const Duration timeout = Duration(seconds: 30);

  final http.Client _client = http.Client();

  Future<SupabaseSession> signIn({required String anonKey, required String email, required String password, required String url}) =>
      _auth(anonKey: anonKey, body: <String, String>{'email': email, 'password': password}, email: email, path: '/auth/v1/token?grant_type=password', url: url);

  Future<SupabaseSession> signUp({required String anonKey, required String email, required String password, required String url}) =>
      _auth(anonKey: anonKey, body: <String, String>{'email': email, 'password': password}, email: email, path: '/auth/v1/signup', url: url);

  Future<SupabaseSession> refresh({required String anonKey, required SupabaseSession session, required String url}) =>
      _auth(anonKey: anonKey, body: <String, String>{'refresh_token': session.refreshToken}, email: session.email, path: '/auth/v1/token?grant_type=refresh_token', url: url);

  Future<List<Map<String, dynamic>>> select({required String anonKey, required String path, required SupabaseSession session, required String url}) async {
    final http.Response response = await _client.get(Uri.parse('$url/rest/v1/$path'), headers: _headers(anonKey, session)).timeout(timeout);
    _check(response);
    return (jsonDecode(response.body) as List<dynamic>).cast<Map<String, dynamic>>();
  }

  Future<void> upsert({required String anonKey, required String conflict, required List<Map<String, dynamic>> rows, required SupabaseSession session, required String table, required String url}) async {
    if (rows.isEmpty) return;
    final http.Response response = await _client
        .post(Uri.parse('$url/rest/v1/$table?on_conflict=$conflict'), body: jsonEncode(rows), headers: <String, String>{..._headers(anonKey, session), 'Prefer': 'resolution=merge-duplicates,return=minimal'})
        .timeout(timeout);
    _check(response);
  }

  Future<void> update({required String anonKey, required String filter, required Map<String, dynamic> values, required SupabaseSession session, required String table, required String url}) async {
    final http.Response response = await _client.patch(Uri.parse('$url/rest/v1/$table?$filter'), body: jsonEncode(values), headers: <String, String>{..._headers(anonKey, session), 'Prefer': 'return=minimal'}).timeout(timeout);
    _check(response);
  }

  void close() => _client.close();

  Future<SupabaseSession> _auth({required String anonKey, required Map<String, String> body, required String email, required String path, required String url}) async {
    final http.Response response = await _client.post(Uri.parse('$url$path'), body: jsonEncode(body), headers: <String, String>{'Content-Type': 'application/json', 'apikey': anonKey}).timeout(timeout);
    _check(response);
    final Map<String, dynamic> json = jsonDecode(response.body) as Map<String, dynamic>;
    final String? accessToken = json['access_token'] as String?;
    if (accessToken == null) throw const SupabaseException(400, 'Check your email to confirm the account, then sign in.');
    return SupabaseSession(expiresAt: DateTime.now().millisecondsSinceEpoch + ((json['expires_in'] as num?)?.toInt() ?? 3600) * 1000, accessToken: accessToken, email: email, refreshToken: json['refresh_token'] as String? ?? '');
  }

  Map<String, String> _headers(String anonKey, SupabaseSession session) => <String, String>{'Authorization': 'Bearer ${session.accessToken}', 'Content-Type': 'application/json', 'apikey': anonKey};

  void _check(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) return;
    String message = response.body;
    try {
      final Map<String, dynamic> json = jsonDecode(response.body) as Map<String, dynamic>;
      message = (json['msg'] ?? json['message'] ?? json['error_description'] ?? json['error'] ?? response.body).toString();
    } catch (_) {
      message = response.body;
    }
    throw SupabaseException(response.statusCode, message);
  }
}
