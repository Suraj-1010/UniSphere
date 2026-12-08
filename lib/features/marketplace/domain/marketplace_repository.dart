import 'dart:typed_data';

import 'package:unisphere/features/marketplace/domain/entities/marketplace_entities.dart';

/// Repository contract for Module 7: Student Marketplace (`marketplace_listings`
/// and `marketplace_favorites`).
abstract interface class MarketplaceRepository {
  bool get isCloudBacked;
  String get activeUserId;
  String get activeUserName;

  Future<List<MarketplaceListingEntity>> fetchListings();
  Future<MarketplaceListingEntity> saveListing(
    MarketplaceListingEntity listing,
  );
  Future<void> deleteListing(String listingId);

  Future<Set<String>> fetchFavoriteListingIds();
  Future<Set<String>> toggleFavorite(String listingId);

  Future<String> uploadProductPhoto({
    required Uint8List bytes,
    required String extension,
    required String mimeType,
  });
}
