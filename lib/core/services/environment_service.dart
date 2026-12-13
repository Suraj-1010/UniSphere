import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

/// Compile-time and runtime environment configuration injected via
/// `--dart-define`, `--dart-define-from-file=.env.json`, or the Render
/// `/api/public-config` endpoint when hosted on Web.
///
/// Secret backend keys (such as Gemini, OpenRouter, or Groq keys) must NEVER be
/// passed to the Flutter client; AI requests route through secured backend
/// proxy endpoints (`/api/ai-assistant` on Render or Supabase Edge Functions).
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

  /// Resolves compile-time defines and, on Flutter Web deployments (such as
  /// Render), optionally merges public non-secret configuration from
  /// `/api/public-config` so database and AI proxy URLs can be changed in
  /// hosting environment variables without committing keys or rebuilding.
  static Future<EnvironmentConfig> resolveRuntime({http.Client? client}) async {
    final EnvironmentConfig base = EnvironmentConfig.fromDartDefines();
    if (!kIsWeb) {
      return base;
    }

    final http.Client httpClient = client ?? http.Client();
    try {
      final Uri configUri = Uri.base.resolve('/api/public-config');
      final http.Response response = await httpClient
          .get(configUri)
          .timeout(const Duration(seconds: 3));
      if (response.statusCode != 200) {
        return base;
      }

      final Object? decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        return base;
      }

      final String runtimeSupabaseUrl =
          (decoded['supabaseUrl'] as String?)?.trim() ?? '';
      final String runtimeSupabaseAnonKey =
          (decoded['supabaseAnonKey'] as String?)?.trim() ?? '';
      final String runtimeAiApiBaseUrl =
          (decoded['aiApiBaseUrl'] as String?)?.trim() ?? '';
      final String runtimeEnv =
          (decoded['environment'] as String?)?.trim() ?? '';

      return EnvironmentConfig(
        environment: runtimeEnv.isNotEmpty ? runtimeEnv : base.environment,
        supabaseUrl: base.supabaseUrl.trim().isNotEmpty
            ? base.supabaseUrl
            : runtimeSupabaseUrl,
        supabaseAnonKey: base.supabaseAnonKey.trim().isNotEmpty
            ? base.supabaseAnonKey
            : runtimeSupabaseAnonKey,
        aiApiBaseUrl: base.aiApiBaseUrl.trim().isNotEmpty
            ? base.aiApiBaseUrl
            : runtimeAiApiBaseUrl,
      );
    } catch (_) {
      return base;
    } finally {
      if (client == null) {
        httpClient.close();
      }
    }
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
