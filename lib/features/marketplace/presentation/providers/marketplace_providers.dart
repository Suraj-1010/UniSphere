import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:unisphere/core/services/preferences_service.dart';
import 'package:unisphere/core/services/supabase_service.dart';
import 'package:unisphere/features/authentication/domain/entities/auth_user_entity.dart';
import 'package:unisphere/features/authentication/presentation/providers/auth_providers.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';
import 'package:unisphere/features/marketplace/data/marketplace_repository_impl.dart';
import 'package:unisphere/features/marketplace/domain/entities/marketplace_entities.dart';
import 'package:unisphere/features/marketplace/domain/marketplace_repository.dart';
import 'package:unisphere/features/profile/domain/entities/student_profile.dart';
import 'package:unisphere/features/profile/presentation/providers/profile_providers.dart';

final Provider<MarketplaceRepository> marketplaceRepositoryProvider =
    Provider<MarketplaceRepository>((Ref ref) {
  final SharedPreferences prefs = ref
      .watch(preferencesServiceProvider)
      .sharedPreferences;
  final SupabaseClient? client = ref.watch(supabaseClientProvider);
  final AuthSessionUser? user = ref.watch(currentAuthUserProvider);
  final StudentProfile? profile = ref
      .watch(currentStudentProfileProvider)
      .value;

  if (client != null && user != null) {
    final String name = (profile?.fullName.trim().isNotEmpty ?? false)
        ? profile!.fullName.trim()
        : (user.fullNameMetadata ?? 'Student');
    return SupabaseMarketplaceRepository(
      client: client,
      prefs: prefs,
      activeUserId: user.id,
      activeUserName: name,
    );
  }
  return LocalMarketplaceRepository(prefs);
});

class MarketplaceListingsNotifier
    extends AsyncNotifier<List<MarketplaceListingEntity>> {
  @override
  Future<List<MarketplaceListingEntity>> build() async {
    final Set<String> blockedIds = ref.watch(blockedUserIdsProvider);
    final List<MarketplaceListingEntity> all = await ref
        .watch(marketplaceRepositoryProvider)
        .fetchListings();
    return all
        .where(
          (MarketplaceListingEntity l) => !blockedIds.contains(l.sellerId),
        )
        .toList();
  }

  Future<MarketplaceListingEntity> saveListing(
    MarketplaceListingEntity listing,
  ) async {
    final MarketplaceListingEntity saved = await ref
        .read(marketplaceRepositoryProvider)
        .saveListing(listing);
    ref.invalidateSelf();
    await future;
    return saved;
  }

  Future<void> toggleSold(MarketplaceListingEntity listing) async {
    await saveListing(listing.copyWith(isSold: !listing.isSold));
  }

  Future<void> deleteListing(String listingId) async {
    await ref.read(marketplaceRepositoryProvider).deleteListing(listingId);
    ref.invalidateSelf();
    await future;
  }
}

final AsyncNotifierProvider<
  MarketplaceListingsNotifier,
  List<MarketplaceListingEntity>
>
marketplaceListingsProvider = AsyncNotifierProvider<
  MarketplaceListingsNotifier,
  List<MarketplaceListingEntity>
>(MarketplaceListingsNotifier.new);

class MarketplaceFavoritesNotifier extends AsyncNotifier<Set<String>> {
  @override
  Future<Set<String>> build() {
    return ref.watch(marketplaceRepositoryProvider).fetchFavoriteListingIds();
  }

  Future<void> toggleFavorite(String listingId) async {
    final Set<String> updated = await ref
        .read(marketplaceRepositoryProvider)
        .toggleFavorite(listingId);
    state = AsyncData<Set<String>>(updated);
  }
}

final AsyncNotifierProvider<MarketplaceFavoritesNotifier, Set<String>>
marketplaceFavoritesProvider =
    AsyncNotifierProvider<MarketplaceFavoritesNotifier, Set<String>>(
      MarketplaceFavoritesNotifier.new,
    );
