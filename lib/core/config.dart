/// Build-time configuration, read from `--dart-define`. Nothing here is a
/// secret: the anon key is public by design and security comes from row-level
/// security. The service-role key must never appear in this app.
class AppConfig {
  const AppConfig({this.supabaseUrl = '', this.supabaseAnonKey = '', this.mizanApiUrl = ''});

  /// Values compiled in with `--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...`
  /// and `--dart-define=MIZAN_API_URL=...`.
  static const AppConfig fromEnvironment = AppConfig(
    supabaseUrl: String.fromEnvironment('SUPABASE_URL'),
    supabaseAnonKey: String.fromEnvironment('SUPABASE_ANON_KEY'),
    mizanApiUrl: String.fromEnvironment('MIZAN_API_URL'),
  );

  final String supabaseUrl;
  final String supabaseAnonKey;

  /// Base URL of the agent backend (`POST /ask`, D12). Independent of the
  /// Supabase keys: either can be set without the other.
  final String mizanApiUrl;

  /// False means demo mode: the app runs on demo data with no network.
  bool get isConfigured => supabaseUrl.trim().isNotEmpty && supabaseAnonKey.trim().isNotEmpty;

  /// False means the Agents page stays on its pre-run sessions and makes no
  /// network call (D13). There is no default URL.
  bool get hasAgentApi => agentApiBase != null;

  /// [mizanApiUrl] trimmed and without a trailing slash, or null when it is
  /// missing or not an http(s) URL.
  Uri? get agentApiBase {
    var raw = mizanApiUrl.trim();
    while (raw.endsWith('/')) {
      raw = raw.substring(0, raw.length - 1);
    }
    final uri = Uri.tryParse(raw);
    if (uri == null || !(uri.isScheme('http') || uri.isScheme('https')) || uri.host.isEmpty) {
      return null;
    }
    return uri;
  }
}
