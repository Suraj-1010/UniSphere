import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:unisphere/app/app.dart';
import 'package:unisphere/app/router.dart';
import 'package:unisphere/core/services/preferences_service.dart';
import 'package:unisphere/features/social/presentation/providers/social_providers.dart';

const Size phone = Size(390, 844);
const Size smallPhone = Size(320, 640);
const Size tablet = Size(820, 1180);
const Size desktop = Size(1440, 900);

/// Runs the whole app offline at [size] and returns its provider container.
Future<ProviderContainer> pumpUniSphere(
  WidgetTester tester, {
  Size size = phone,
  bool sampleCampus = false,
  Map<String, Object> prefs = const <String, Object>{},
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(prefs);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        preferencesServiceProvider.overrideWithValue(
          PreferencesService(await SharedPreferences.getInstance()),
        ),
      ],
      child: const UniSphereApp(),
    ),
  );
  await tester.pumpAndSettle();
  final ProviderContainer container = ProviderScope.containerOf(
    tester.element(find.byType(UniSphereApp)),
  );
  if (sampleCampus) {
    await tester.runAsync(
      () => container.read(sampleCampusProvider.notifier).load(),
    );
    await tester.pumpAndSettle();
  }
  return container;
}

/// Opens [location] the way a link would.
Future<void> openRoute(
  WidgetTester tester,
  ProviderContainer container,
  String location,
) async {
  container.read(appRouterProvider).go(location);
  await tester.pumpAndSettle();
}
