import 'supabase_keys.dart';

/// Values come from --dart-define / env.json when given (run_app.bat),
/// otherwise from lib/core/supabase_keys.dart, so VS Code's Run button works.
class Env {
  static const _url = String.fromEnvironment('SUPABASE_URL');
  static const _key = String.fromEnvironment('SUPABASE_ANON_KEY');

  static String get supabaseUrl => _url.isNotEmpty ? _url : supabaseUrlDefault;
  static String get supabaseAnonKey => _key.isNotEmpty ? _key : supabaseAnonKeyDefault;

  /// Only addresses on this domain may register, e.g. "lus.ac.bd".
  /// Empty (the default) accepts any email, for testing with Gmail.
  static const universityEmailDomain =
      String.fromEnvironment('UNIVERSITY_EMAIL_DOMAIN', defaultValue: '');
}
