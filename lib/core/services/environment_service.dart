import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Compile-time environment configuration injected via `--dart-define` or
/// `--dart-define-from-file=.env.json`.
///
/// Secret backend keys (such as Gemini or OpenRouter keys) must NEVER be
/// passed to the Flutter client; AI requests route through secured Supabase
/// Edge Functions / backend endpoints.
class EnvironmentConfig {
  const EnvironmentConfig({
    required this.environment,
    required this.supabaseUrl,
    required this.supabaseAnonKey,
    required this.aiApiBaseUrl,
  });

  factory EnvironmentConfig.fromDartDefines() {
    return const EnvironmentConfig(
      environment: String.fromEnvironment(
        'APP_ENV',
        defaultValue: 'development',
      ),
      supabaseUrl: String.fromEnvironment('SUPABASE_URL'),
      supabaseAnonKey: String.fromEnvironment('SUPABASE_ANON_KEY'),
      aiApiBaseUrl: String.fromEnvironment('AI_API_BASE_URL'),
    );
  }

  final String environment;
  final String supabaseUrl;
  final String supabaseAnonKey;
  final String aiApiBaseUrl;

  /// Returns `true` only for `https://` endpoints (or loopback addresses during
  /// local development) so production traffic is always TLS-encrypted.
  static bool isSecureEndpointUrl(String rawUrl) {
    final String trimmed = rawUrl.trim();
    if (trimmed.isEmpty) {
      return false;
    }
    final Uri? uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasAuthority) {
      return false;
    }
    if (uri.scheme == 'https') {
      return true;
    }
    if (uri.scheme == 'http') {
      return uri.host == 'localhost' ||
          uri.host == '127.0.0.1' ||
          uri.host == '10.0.2.2';
    }
    return false;
  }

  /// Whether public Supabase project URL and anon key have been supplied over a
  /// secure transport.
  bool get isSupabaseConfigured =>
      isSecureEndpointUrl(supabaseUrl) && supabaseAnonKey.trim().isNotEmpty;

  /// Whether a secured AI backend proxy endpoint has been supplied over HTTPS.
  bool get isAiEndpointConfigured => isSecureEndpointUrl(aiApiBaseUrl);
}

final Provider<EnvironmentConfig> environmentConfigProvider =
    Provider<EnvironmentConfig>((Ref ref) {
  return EnvironmentConfig.fromDartDefines();
});
