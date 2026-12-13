import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:unisphere/app/app.dart';
import 'package:unisphere/core/services/environment_service.dart';
import 'package:unisphere/core/services/preferences_service.dart';
import 'package:unisphere/core/services/supabase_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  final EnvironmentConfig envConfig = await EnvironmentConfig.resolveRuntime();
  final (SharedPreferences sharedPreferences, SupabaseClient? supabaseClient) =
      await (
        SharedPreferences.getInstance(),
        SupabaseBootstrap.initializeIfConfigured(envConfig),
      ).wait;

  runApp(
    ProviderScope(
      overrides: [
        environmentConfigProvider.overrideWithValue(envConfig),
        preferencesServiceProvider.overrideWithValue(
          PreferencesService(sharedPreferences),
        ),
        supabaseClientProvider.overrideWithValue(supabaseClient),
      ],
      child: const UniSphereApp(),
    ),
  );
}
