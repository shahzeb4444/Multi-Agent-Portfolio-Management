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
}
