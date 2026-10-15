/// Build-time configuration, read from `--dart-define`. Nothing here is a
/// secret: the anon key is public by design and security comes from row-level
/// security. The service-role key must never appear in this app.
class AppConfig {
  const AppConfig({this.supabaseUrl = '', this.supabaseAnonKey = ''});

  /// Values compiled in with `--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...`.
  static const AppConfig fromEnvironment = AppConfig(
    supabaseUrl: String.fromEnvironment('SUPABASE_URL'),
    supabaseAnonKey: String.fromEnvironment('SUPABASE_ANON_KEY'),
  );

  final String supabaseUrl;
  final String supabaseAnonKey;

  /// False means demo mode: the app runs on demo data with no network.
  bool get isConfigured => supabaseUrl.trim().isNotEmpty && supabaseAnonKey.trim().isNotEmpty;
}
