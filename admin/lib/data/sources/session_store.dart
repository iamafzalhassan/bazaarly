import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'supabase_source.dart';

class SessionStore {
  static const String _key = 'admin_session';

  final SharedPreferencesAsync _preferences = SharedPreferencesAsync();

  Future<void> clear() => _preferences.remove(_key);

  Future<SupabaseSession?> read() async {
    final String? raw = await _preferences.getString(_key);
    if (raw == null) return null;
    try {
      return SupabaseSession.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> write(SupabaseSession session) => _preferences.setString(_key, jsonEncode(session.toJson()));
}
