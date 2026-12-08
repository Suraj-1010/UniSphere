import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:unisphere/core/services/environment_service.dart';

/// Initializes [Supabase] when compile-time credentials are present and exposes
/// the nullable [SupabaseClient] cleanly to repositories.
abstract final class SupabaseBootstrap {
  static Future<SupabaseClient?> initializeIfConfigured(
    EnvironmentConfig config,
  ) async {
    if (!config.isSupabaseConfigured) {
      return null;
    }

    final Supabase supabase = await Supabase.initialize(
      url: config.supabaseUrl,
      publishableKey: config.supabaseAnonKey,
      authOptions: const FlutterAuthClientOptions(
        authFlowType: AuthFlowType.pkce,
      ),
    );
    return supabase.client;
  }
}

/// Overridden in `main.dart` with the initialized [SupabaseClient] (or `null`
/// when running locally without `.env.json` credentials).
final Provider<SupabaseClient?> supabaseClientProvider =
    Provider<SupabaseClient?>((Ref ref) => null);
