abstract final class AppConfig {
  static const String supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');

  static bool get hasSupabase => supabaseUrl.startsWith('https://') && supabaseAnonKey.isNotEmpty;
}
