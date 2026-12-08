import 'package:flutter/material.dart';

/// All 8 required student marketplace categories (`public.marketplace_listings`).
enum MarketplaceCategory {
  textbooks('textbooks', 'Textbooks', Icons.menu_book_rounded),
  electronics('electronics', 'Electronics', Icons.laptop_mac_rounded),
  furniture('furniture', 'Furniture', Icons.chair_outlined),
  clothing('clothing', 'Clothing', Icons.checkroom_rounded),
  bagsAccessories('bags_accessories', 'Bags & Accessories', Icons.backpack_outlined),
  bicycles('bicycles', 'Bicycles', Icons.pedal_bike_rounded),
  universitySupplies('university_supplies', 'University Supplies', Icons.architecture_rounded),
  other('other', 'Other Products', Icons.inventory_2_outlined);

  const MarketplaceCategory(this.dbValue, this.label, this.icon);

  final String dbValue;
  final String label;
  final IconData icon;

  static MarketplaceCategory fromDb(String raw) {
    for (final MarketplaceCategory c in MarketplaceCategory.values) {
      if (c.dbValue == raw) {
        return c;
      }
    }
    return MarketplaceCategory.other;
  }
}

/// Student product listing mapped to `public.marketplace_listings`.
class MarketplaceListingEntity {
  const MarketplaceListingEntity({
    required this.id,
    required this.sellerId,
    required this.sellerName,
    required this.title,
    required this.description,
    required this.price,
    required this.currencyCode,
    required this.category,
    required this.createdAt,
    this.sellerUniversity,
    this.photoUrls = const <String>[],
    this.isSold = false,
    this.isSynced = false,
  });

  final String id;
  final String sellerId;
  final String sellerName;
  final String? sellerUniversity;
  final String title;
  final String description;
  final double price;
  final String currencyCode;
  final MarketplaceCategory category;
  final List<String> photoUrls;
  final bool isSold;
  final DateTime createdAt;
  final bool isSynced;

  MarketplaceListingEntity copyWith({
    String? title,
    String? description,
    double? price,
    MarketplaceCategory? category,
    List<String>? photoUrls,
    bool? isSold,
    bool? isSynced,
  }) {
    return MarketplaceListingEntity(
      id: id,
      sellerId: sellerId,
      sellerName: sellerName,
      sellerUniversity: sellerUniversity,
      title: title ?? this.title,
      description: description ?? this.description,
      price: price ?? this.price,
      currencyCode: currencyCode,
      category: category ?? this.category,
      photoUrls: photoUrls ?? this.photoUrls,
      isSold: isSold ?? this.isSold,
      createdAt: createdAt,
      isSynced: isSynced ?? this.isSynced,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'seller_id': sellerId,
        'seller_name': sellerName,
        'seller_university': sellerUniversity,
        'title': title.trim(),
        'description': description.trim(),
        'price': price,
        'currency_code': currencyCode.toUpperCase(),
        'category': category.dbValue,
        'photo_urls': photoUrls,
        'is_sold': isSold,
        'created_at': createdAt.toUtc().toIso8601String(),
        'is_synced': isSynced,
      };

  factory MarketplaceListingEntity.fromJson(
    Map<String, dynamic> json, {
    bool? syncedOverride,
  }) {
    final List<dynamic> rawPhotos =
        (json['photo_urls'] as List<dynamic>?) ?? const <dynamic>[];
    return MarketplaceListingEntity(
      id: json['id'] as String,
      sellerId: json['seller_id'] as String,
      sellerName: (json['seller_name'] as String?) ?? 'Student Seller',
      sellerUniversity: json['seller_university'] as String?,
      title: (json['title'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      price: (json['price'] as num).toDouble(),
      currencyCode: (json['currency_code'] as String?) ?? 'USD',
      category: MarketplaceCategory.fromDb(
        (json['category'] as String?) ?? 'other',
      ),
      photoUrls: rawPhotos.map((dynamic e) => e.toString()).toList(),
      isSold: (json['is_sold'] as bool?) ?? false,
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
      isSynced: syncedOverride ?? ((json['is_synced'] as bool?) ?? false),
    );
  }
}
