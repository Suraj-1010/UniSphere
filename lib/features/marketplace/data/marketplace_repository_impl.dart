import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:unisphere/core/constants/app_constants.dart';
import 'package:unisphere/core/errors/app_exception.dart';
import 'package:unisphere/features/marketplace/domain/entities/marketplace_entities.dart';
import 'package:unisphere/features/marketplace/domain/marketplace_repository.dart';
import 'package:uuid/uuid.dart';

/// Cloud-backed [MarketplaceRepository] persisting listings, favorites, and
/// multi-photo uploads in Supabase.
class SupabaseMarketplaceRepository implements MarketplaceRepository {
  const SupabaseMarketplaceRepository({
    required this.client,
    required this.prefs,
    required this.activeUserId,
    required this.activeUserName,
  });

  static const Uuid _uuid = Uuid();

  final SupabaseClient client;
  final SharedPreferences prefs;

  @override
  final String activeUserId;

  @override
  final String activeUserName;

  @override
  bool get isCloudBacked => true;

  @override
  Future<List<MarketplaceListingEntity>> fetchListings() async {
    final List<Map<String, dynamic>> rows = await client
        .from('marketplace_listings')
        .select()
        .order('created_at', ascending: false);
    return rows
        .map(
          (Map<String, dynamic> r) =>
              MarketplaceListingEntity.fromJson(r, syncedOverride: true),
        )
        .toList();
  }

  @override
  Future<MarketplaceListingEntity> saveListing(
    MarketplaceListingEntity listing,
  ) async {
    if (listing.price < 0) {
      throw const AppException(
        code: 'invalid_price',
        message: 'Listing price cannot be negative.',
      );
    }
    final Map<String, dynamic> payload = listing
        .copyWith(isSynced: true)
        .toJson()
      ..remove('is_synced')
      ..['seller_id'] = activeUserId;

    final Map<String, dynamic> saved = await client
        .from('marketplace_listings')
        .upsert(payload)
        .select()
        .single();
    return MarketplaceListingEntity.fromJson(saved, syncedOverride: true);
  }

  @override
  Future<void> deleteListing(String listingId) async {
    await client
        .from('marketplace_listings')
        .delete()
        .eq('id', listingId)
        .eq('seller_id', activeUserId);
  }

  @override
  Future<Set<String>> fetchFavoriteListingIds() async {
    final List<Map<String, dynamic>> rows = await client
        .from('marketplace_favorites')
        .select('listing_id')
        .eq('user_id', activeUserId);
    return rows.map((Map<String, dynamic> r) => r['listing_id'] as String).toSet();
  }

  @override
  Future<Set<String>> toggleFavorite(String listingId) async {
    final Set<String> current = await fetchFavoriteListingIds();
    if (current.contains(listingId)) {
      await client
          .from('marketplace_favorites')
          .delete()
          .eq('user_id', activeUserId)
          .eq('listing_id', listingId);
      current.remove(listingId);
    } else {
      await client.from('marketplace_favorites').insert(<String, dynamic>{
        'user_id': activeUserId,
        'listing_id': listingId,
      });
      current.add(listingId);
    }
    return current;
  }

  @override
  Future<String> uploadProductPhoto({
    required Uint8List bytes,
    required String extension,
    required String mimeType,
  }) async {
    if (bytes.isEmpty || bytes.lengthInBytes > AppConstants.maxAvatarBytes) {
      throw const AppException(
        code: 'invalid_photo',
        message: 'Each photo must be non-empty and smaller than 5 MB.',
      );
    }
    final String path = '$activeUserId/${_uuid.v4()}.$extension';
    await client.storage.from('marketplace').uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: mimeType),
        );
    return client.storage.from('marketplace').getPublicUrl(path);
  }
}

/// Local-persistence [MarketplaceRepository] backed by [SharedPreferences].
class LocalMarketplaceRepository implements MarketplaceRepository {
  const LocalMarketplaceRepository(this._prefs);

  final SharedPreferences _prefs;

  static const String _listingsKey = 'unisphere.local.marketplace.listings';
  static const String _favoritesKey = 'unisphere.local.marketplace.favorites';

  @override
  bool get isCloudBacked => false;

  @override
  String get activeUserId => 'local';

  @override
  String get activeUserName => 'Local Student';

  @override
  Future<List<MarketplaceListingEntity>> fetchListings() async {
    final String? raw = _prefs.getString(_listingsKey);
    if (raw == null || raw.isEmpty) {
      return <MarketplaceListingEntity>[];
    }
    final List<dynamic> list = jsonDecode(raw) as List<dynamic>;
    final List<MarketplaceListingEntity> items = list
        .map(
          (dynamic e) => MarketplaceListingEntity.fromJson(
            e as Map<String, dynamic>,
            syncedOverride: false,
          ),
        )
        .toList();
    items.sort(
      (MarketplaceListingEntity a, MarketplaceListingEntity b) =>
          b.createdAt.compareTo(a.createdAt),
    );
    return items;
  }

  @override
  Future<MarketplaceListingEntity> saveListing(
    MarketplaceListingEntity listing,
  ) async {
    if (listing.price < 0) {
      throw const AppException(
        code: 'invalid_price',
        message: 'Listing price cannot be negative.',
      );
    }
    final MarketplaceListingEntity stored = listing.copyWith(isSynced: false);
    final List<MarketplaceListingEntity> current = await fetchListings();
    final int idx = current.indexWhere((l) => l.id == stored.id);
    if (idx >= 0) {
      current[idx] = stored;
    } else {
      current.insert(0, stored);
    }
    await _prefs.setString(
      _listingsKey,
      jsonEncode(current.map((e) => e.toJson()).toList()),
    );
    return stored;
  }

  @override
  Future<void> deleteListing(String listingId) async {
    final List<MarketplaceListingEntity> current = await fetchListings();
    current.removeWhere((MarketplaceListingEntity l) => l.id == listingId);
    await _prefs.setString(
      _listingsKey,
      jsonEncode(current.map((e) => e.toJson()).toList()),
    );
  }

  @override
  Future<Set<String>> fetchFavoriteListingIds() async {
    final List<String> saved =
        _prefs.getStringList(_favoritesKey) ?? const <String>[];
    return saved.toSet();
  }

  @override
  Future<Set<String>> toggleFavorite(String listingId) async {
    final Set<String> current = await fetchFavoriteListingIds();
    if (current.contains(listingId)) {
      current.remove(listingId);
    } else {
      current.add(listingId);
    }
    await _prefs.setStringList(_favoritesKey, current.toList());
    return current;
  }

  @override
  Future<String> uploadProductPhoto({
    required Uint8List bytes,
    required String extension,
    required String mimeType,
  }) async {
    if (bytes.isEmpty) {
      throw const AppException(
        code: 'empty_photo',
        message: 'Photo bytes cannot be empty.',
      );
    }
    return 'data:$mimeType;base64,${base64Encode(bytes)}';
  }
}
