import 'package:flutter_test/flutter_test.dart';
import 'package:mini_browser/domain/abstractions/session_policy.dart';
import 'package:mini_browser/domain/enums/browser_enums.dart';
import 'package:mini_browser/domain/services/url_resolver.dart';

void main() {
  const resolver = SmartUrlResolver();

  group('SmartUrlResolver', () {
    test('keeps explicit http and https URLs unchanged', () {
      expect(
        resolver.resolve('https://flutter.dev/docs', searchEngine: SearchEngine.google),
        Uri.parse('https://flutter.dev/docs'),
      );
      expect(
        resolver.resolve('http://example.com', searchEngine: SearchEngine.google),
        Uri.parse('http://example.com'),
      );
    });

    test('prepends https:// for bare domain names', () {
      expect(
        resolver.resolve('dart.dev/guides', searchEngine: SearchEngine.google),
        Uri.parse('https://dart.dev/guides'),
      );
    });

    test('prepends http:// for localhost and IPv4 addresses', () {
      expect(
        resolver.resolve('localhost:8080/health', searchEngine: SearchEngine.google),
        Uri.parse('http://localhost:8080/health'),
      );
      expect(
        resolver.resolve('127.0.0.1:3000', searchEngine: SearchEngine.google),
        Uri.parse('http://127.0.0.1:3000'),
      );
    });

    test('builds search URI for plain search terms using selected SearchEngine', () {
      final duckUri = resolver.resolve(
        'flutter state management',
        searchEngine: SearchEngine.duckDuckGo,
      );
      expect(duckUri?.host, 'duckduckgo.com');
      expect(duckUri?.queryParameters['q'], 'flutter state management');
    });

    test('returns null on blank input', () {
      expect(
        resolver.resolve('   ', searchEngine: SearchEngine.google),
        isNull,
      );
    });
  });

  group('ConnectionSecurity enum', () {
    test('classifies https, http, localhost, and null URIs', () {
      expect(
        ConnectionSecurity.fromUri(Uri.parse('https://flutter.dev')),
        ConnectionSecurity.secure,
      );
      expect(
        ConnectionSecurity.fromUri(Uri.parse('http://example.com')),
        ConnectionSecurity.insecure,
      );
      expect(
        ConnectionSecurity.fromUri(Uri.parse('http://localhost:8080')),
        ConnectionSecurity.local,
      );
      expect(ConnectionSecurity.fromUri(null), ConnectionSecurity.unknown);
    });
  });

  group('SessionPrivacyPolicy', () {
    test('maps PrivacyMode to expected policy strategy', () {
      final ephemeral = SessionPrivacyPolicy.fromMode(PrivacyMode.ephemeral);
      final standard = SessionPrivacyPolicy.fromMode(PrivacyMode.standard);

      expect(ephemeral, isA<EphemeralSessionPolicy>());
      expect(ephemeral.shouldRecordHistory, isFalse);

      expect(standard, isA<StandardSessionPolicy>());
      expect(standard.shouldRecordHistory, isTrue);
    });
  });
}
