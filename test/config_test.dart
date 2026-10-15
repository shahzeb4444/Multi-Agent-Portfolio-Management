import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio_app/core/config.dart';

void main() {
  group('AppConfig', () {
    test('no keys means demo mode', () {
      expect(const AppConfig().isConfigured, isFalse);
      // The test run passes no --dart-define, so the real environment is demo too.
      expect(AppConfig.fromEnvironment.isConfigured, isFalse);
    });

    test('a URL without a key is still demo mode', () {
      expect(const AppConfig(supabaseUrl: 'https://x.supabase.co').isConfigured, isFalse);
      expect(const AppConfig(supabaseAnonKey: 'k').isConfigured, isFalse);
    });

    test('blank values are demo mode', () {
      expect(const AppConfig(supabaseUrl: '  ', supabaseAnonKey: ' ').isConfigured, isFalse);
    });

    test('both values present means Supabase mode', () {
      expect(
        const AppConfig(supabaseUrl: 'https://x.supabase.co', supabaseAnonKey: 'k').isConfigured,
        isTrue,
      );
    });
  });

  group('AppConfig agent API', () {
    test('no MIZAN_API_URL means the agents stay on demo sessions', () {
      expect(const AppConfig().hasAgentApi, isFalse);
      expect(const AppConfig().agentApiBase, isNull);
      // No default URL: the test run passes no --dart-define.
      expect(AppConfig.fromEnvironment.hasAgentApi, isFalse);
    });

    test('blank or non-http values are treated as missing', () {
      for (final v in ['  ', 'localhost:8000', 'ftp://x', 'http://', 'not a url']) {
        expect(AppConfig(mizanApiUrl: v).hasAgentApi, isFalse, reason: v);
      }
    });

    test('a URL is trimmed and loses its trailing slash', () {
      final base = const AppConfig(mizanApiUrl: ' http://localhost:8000/ ').agentApiBase;
      expect(base.toString(), 'http://localhost:8000');
      expect(const AppConfig(mizanApiUrl: 'https://api.example.org/mizan').agentApiBase.toString(),
          'https://api.example.org/mizan');
    });

    test('the agent API is independent of the Supabase keys', () {
      expect(const AppConfig(mizanApiUrl: 'http://localhost:8000').isConfigured, isFalse);
      expect(const AppConfig(mizanApiUrl: 'http://localhost:8000').hasAgentApi, isTrue);
      expect(
        const AppConfig(supabaseUrl: 'https://x.supabase.co', supabaseAnonKey: 'k').hasAgentApi,
        isFalse,
      );
    });
  });
}
