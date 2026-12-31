import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';

/// Builds links other people can open. There is nothing to link to while the
/// app keeps its data on this device only, so then there is no link at all.
abstract final class ShareLinks {
  /// Web address of this app, for builds that are not running in a browser.
  static const String _publicAppUrl = String.fromEnvironment('PUBLIC_APP_URL');

  static String? forRoute(WidgetRef ref, String route) {
    if (!ref.read(communityRepositoryProvider).isCloudBacked) {
      return null;
    }
    return build(
      route,
      base: kIsWeb ? Uri.base : Uri.tryParse(_publicAppUrl),
    );
  }

  @visibleForTesting
  static String? build(String route, {required Uri? base}) {
    if (base == null || !base.hasAuthority || !base.scheme.startsWith('http')) {
      return null;
    }
    final String path = base.path.endsWith('/') ? base.path : '${base.path}/';
    return '${base.origin}$path#$route';
  }
}
