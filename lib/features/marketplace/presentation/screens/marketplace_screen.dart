import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/utils/currency_formatter.dart';
import 'package:unisphere/core/utils/responsive_layout.dart';
import 'package:unisphere/core/utils/validators.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/core/widgets/unisphere_empty_state.dart';
import 'package:unisphere/core/widgets/unisphere_text_field.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';
import 'package:unisphere/features/marketplace/domain/entities/marketplace_entities.dart';
import 'package:unisphere/features/marketplace/domain/marketplace_repository.dart';
import 'package:unisphere/features/marketplace/presentation/providers/marketplace_providers.dart';
import 'package:unisphere/features/profile/presentation/providers/user_preferences_provider.dart';
import 'package:unisphere/shared/models/social_models.dart';
import 'package:unisphere/shared/widgets/moderation_sheets.dart';
import 'package:unisphere/shared/widgets/status_badge.dart';
import 'package:uuid/uuid.dart';

/// Module 7: Student Marketplace screen with 8 categories, multi-photo
/// uploads, search, category/price/favorites filters, sold status, buyer-seller
/// messaging, reporting, and blocking.
class MarketplaceScreen extends ConsumerStatefulWidget {
  const MarketplaceScreen({super.key});

  @override
  ConsumerState<MarketplaceScreen> createState() => _MarketplaceScreenState();
}

class _MarketplaceScreenState extends ConsumerState<MarketplaceScreen> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _maxPriceController = TextEditingController();
  MarketplaceCategory? _selectedCategory;
  bool _favoritesOnly = false;

  @override
  void dispose() {
    _searchController.dispose();
    _maxPriceController.dispose();
    super.dispose();
  }

  Future<void> _showListingForm({
    MarketplaceListingEntity? existing,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ListingFormSheet(existing: existing),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<MarketplaceListingEntity> listings =
        ref.watch(marketplaceListingsProvider).value ??
        const <MarketplaceListingEntity>[];
    final Set<String> favoriteIds =
        ref.watch(marketplaceFavoritesProvider).value ?? const <String>{};
    final String myUserId = ref
        .watch(marketplaceRepositoryProvider)
        .activeUserId;
    final TextTheme textTheme = Theme.of(context).textTheme;

    final String query = _searchController.text.trim().toLowerCase();
    final double? maxPrice = double.tryParse(_maxPriceController.text.trim());

    final List<MarketplaceListingEntity> visible = listings.where((
      MarketplaceListingEntity item,
    ) {
      if (_favoritesOnly && !favoriteIds.contains(item.id)) {
        return false;
      }
      if (_selectedCategory != null && item.category != _selectedCategory) {
        return false;
      }
      if (maxPrice != null && item.price > maxPrice) {
        return false;
      }
      if (query.isNotEmpty &&
          !item.title.toLowerCase().contains(query) &&
          !item.description.toLowerCase().contains(query)) {
        return false;
      }
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Student Marketplace'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Messages',
            onPressed: () => context.push(AppRoutes.messages),
            icon: const Icon(Icons.chat_bubble_outline_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: ResponsiveLayout.maxContentWidth,
            ),
            child: Column(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.xs,
                    AppSpacing.md,
                    AppSpacing.xs,
                  ),
                  child: Column(
                    children: <Widget>[
                      UniSphereCard(
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        borderColor: AppColors.info.withValues(alpha: 0.35),
                        child: Row(
                          children: <Widget>[
                            const Icon(
                              Icons.verified_user_outlined,
                              color: AppColors.info,
                              size: 18,
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Expanded(
                              child: Text(
                                'Peer-to-peer campus listings only. Meet in public campus areas—UniSphere never collects payment card info.',
                                style: textTheme.bodySmall,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        children: <Widget>[
                          Expanded(
                            flex: 2,
                            child: TextField(
                              controller: _searchController,
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                hintText: 'Search textbooks, laptops...',
                                prefixIcon: Icon(Icons.search_rounded),
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: TextField(
                              controller: _maxPriceController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                hintText: 'Max Price',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.xxs,
                  ),
                  child: Row(
                    children: <Widget>[
                      ChoiceChip(
                        label: const Text('All Categories'),
                        selected: _selectedCategory == null && !_favoritesOnly,
                        onSelected: (_) => setState(() {
                          _selectedCategory = null;
                          _favoritesOnly = false;
                        }),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      FilterChip(
                        label: const Text('Saved'),
                        selected: _favoritesOnly,
                        onSelected: (bool v) =>
                            setState(() => _favoritesOnly = v),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      ...MarketplaceCategory.values.map((
                        MarketplaceCategory cat,
                      ) {
                        return Padding(
                          padding: const EdgeInsets.only(right: AppSpacing.xs),
                          child: ChoiceChip(
                            label: Text(cat.label),
                            selected: _selectedCategory == cat,
                            onSelected: (_) => setState(
                              () => _selectedCategory =
                                  _selectedCategory == cat ? null : cat,
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
                Expanded(
                  child: visible.isEmpty
                      ? Center(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(AppSpacing.lg),
                            child: UniSphereEmptyState(
                              icon: Icons.storefront_outlined,
                              title: listings.isEmpty
                                  ? 'No campus listings yet'
                                  : 'No products match your filter',
                              description:
                                  'List used textbooks, electronics, dorm furniture, or bicycles for fellow students.',
                              actionLabel: 'List an Item',
                              onAction: _showListingForm,
                            ),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.md,
                            AppSpacing.sm,
                            AppSpacing.md,
                            96,
                          ),
                          itemCount: visible.length,
                          itemBuilder: (BuildContext context, int index) {
                            final MarketplaceListingEntity item =
                                visible[index];
                            final bool isMine = item.sellerId == myUserId;
                            final bool isFav = favoriteIds.contains(item.id);

                            return Padding(
                              padding: const EdgeInsets.only(
                                bottom: AppSpacing.sm,
                              ),
                              child: UniSphereCard(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    if (item.photoUrls.isNotEmpty) ...<Widget>[
                                      SizedBox(
                                        height: 132,
                                        child: ListView.separated(
                                          scrollDirection: Axis.horizontal,
                                          itemCount: item.photoUrls.length,
                                          separatorBuilder: (_, _) =>
                                              const SizedBox(
                                                width: AppSpacing.xs,
                                              ),
                                          itemBuilder: (_, int pIdx) =>
                                              _ListingPhotoPreview(
                                                uri: item.photoUrls[pIdx],
                                              ),
                                        ),
                                      ),
                                      const SizedBox(height: AppSpacing.sm),
                                    ],
                                    Row(
                                      children: <Widget>[
                                        StatusBadge(
                                          label: item.category.label,
                                          color: AppColors.accentPurple,
                                          icon: item.category.icon,
                                        ),
                                        if (item.isSold) ...<Widget>[
                                          const SizedBox(width: AppSpacing.xs),
                                          const StatusBadge(
                                            label: 'SOLD',
                                            color: AppColors.error,
                                          ),
                                        ],
                                        const Spacer(),
                                        IconButton(
                                          tooltip: isFav
                                              ? 'Remove favorite'
                                              : 'Save favorite',
                                          visualDensity: VisualDensity.compact,
                                          onPressed: () => ref
                                              .read(
                                                marketplaceFavoritesProvider
                                                    .notifier,
                                              )
                                              .toggleFavorite(item.id),
                                          icon: Icon(
                                            isFav
                                                ? Icons.favorite_rounded
                                                : Icons.favorite_border_rounded,
                                            color: isFav
                                                ? AppColors.error
                                                : null,
                                          ),
                                        ),
                                        PopupMenuButton<String>(
                                          onSelected: (String action) async {
                                            if (action == 'edit') {
                                              await _showListingForm(
                                                existing: item,
                                              );
                                            } else if (action == 'sold') {
                                              await ref
                                                  .read(
                                                    marketplaceListingsProvider
                                                        .notifier,
                                                  )
                                                  .toggleSold(item);
                                            } else if (action == 'delete') {
                                              await ref
                                                  .read(
                                                    marketplaceListingsProvider
                                                        .notifier,
                                                  )
                                                  .deleteListing(item.id);
                                            } else if (action == 'report') {
                                              await ModerationSheets
                                                  .showReportSheet(
                                                    context,
                                                    ref,
                                                    targetType:
                                                        ReportTargetType
                                                            .listing,
                                                    targetId: item.id,
                                                    targetLabel: item.title,
                                                  );
                                            } else if (action == 'block') {
                                              await ref
                                                  .read(
                                                    blockedUsersProvider
                                                        .notifier,
                                                  )
                                                  .blockUser(
                                                    userId: item.sellerId,
                                                    userName: item.sellerName,
                                                  );
                                            }
                                          },
                                          itemBuilder: (_) =>
                                              <PopupMenuEntry<String>>[
                                                if (isMine) ...<
                                                  PopupMenuEntry<String>
                                                >[
                                                  const PopupMenuItem<String>(
                                                    value: 'edit',
                                                    child: Text('Edit Listing'),
                                                  ),
                                                  PopupMenuItem<String>(
                                                    value: 'sold',
                                                    child: Text(
                                                      item.isSold
                                                          ? 'Mark Available'
                                                          : 'Mark as Sold',
                                                    ),
                                                  ),
                                                  const PopupMenuItem<String>(
                                                    value: 'delete',
                                                    child: Text(
                                                      'Delete Listing',
                                                    ),
                                                  ),
                                                ] else ...<
                                                  PopupMenuEntry<String>
                                                >[
                                                  const PopupMenuItem<String>(
                                                    value: 'report',
                                                    child: Text(
                                                      'Report Listing',
                                                    ),
                                                  ),
                                                  const PopupMenuItem<String>(
                                                    value: 'block',
                                                    child: Text('Block Seller'),
                                                  ),
                                                ],
                                              ],
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: AppSpacing.xs),
                                    Row(
                                      children: <Widget>[
                                        Expanded(
                                          child: Text(
                                            item.title,
                                            style: textTheme.titleMedium,
                                          ),
                                        ),
                                        Text(
                                          CurrencyFormatter.format(
                                            item.price,
                                            currencyCode: item.currencyCode,
                                          ),
                                          style: textTheme.titleLarge?.copyWith(
                                            color: AppColors.primaryBlue,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      item.description,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.bodyMedium,
                                    ),
                                    const SizedBox(height: AppSpacing.sm),
                                    Row(
                                      children: <Widget>[
                                        Expanded(
                                          child: Text(
                                            'Seller: ${item.sellerName}',
                                            style: textTheme.bodySmall,
                                          ),
                                        ),
                                        if (!isMine && !item.isSold)
                                          UniSphereButton(
                                            label: 'Message Seller',
                                            icon: Icons
                                                .chat_bubble_outline_rounded,
                                            variant: UniSphereButtonVariant
                                                .secondary,
                                            onPressed: () async {
                                              final ConversationEntity conv =
                                                  await ref
                                                      .read(
                                                        conversationsProvider
                                                            .notifier,
                                                      )
                                                      .openOrCreate(
                                                        peerId: item.sellerId,
                                                        peerName:
                                                            item.sellerName,
                                                        contextType:
                                                            ConversationContextType
                                                                .marketplace,
                                                        contextTitle:
                                                            item.title,
                                                      );
                                              if (context.mounted) {
                                                await context.push(
                                                  AppRoutes.chatThreadPath(
                                                    conv.id,
                                                  ),
                                                );
                                              }
                                            },
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showListingForm,
        icon: const Icon(Icons.add_shopping_cart_rounded),
        label: const Text('Sell Item'),
      ),
    );
  }
}

class _ListingPhotoPreview extends StatelessWidget {
  const _ListingPhotoPreview({required this.uri});

  final String uri;

  @override
  Widget build(BuildContext context) {
    Widget img;
    if (uri.startsWith('data:image')) {
      final int comma = uri.indexOf(',');
      final Uint8List bytes = base64Decode(uri.substring(comma + 1));
      img = Image.memory(bytes, width: 132, height: 132, fit: BoxFit.cover);
    } else {
      img = Image.network(
        uri,
        width: 132,
        height: 132,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const SizedBox(
          width: 132,
          height: 132,
          child: Icon(Icons.broken_image_outlined),
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: img,
    );
  }
}

class _ListingFormSheet extends ConsumerStatefulWidget {
  const _ListingFormSheet({this.existing});

  final MarketplaceListingEntity? existing;

  @override
  ConsumerState<_ListingFormSheet> createState() => _ListingFormSheetState();
}

class _ListingFormSheetState extends ConsumerState<_ListingFormSheet> {
  static const Uuid _uuid = Uuid();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final ImagePicker _picker = ImagePicker();

  late final TextEditingController _titleController;
  late final TextEditingController _priceController;
  late final TextEditingController _descriptionController;
  late MarketplaceCategory _category;
  late List<String> _photoUrls;
  bool _saving = false;
  bool _uploadingPhotos = false;

  @override
  void initState() {
    super.initState();
    final MarketplaceListingEntity? e = widget.existing;
    _titleController = TextEditingController(text: e?.title ?? '');
    _priceController = TextEditingController(
      text: e != null ? e.price.toString() : '',
    );
    _descriptionController = TextEditingController(text: e?.description ?? '');
    _category = e?.category ?? MarketplaceCategory.textbooks;
    _photoUrls = List<String>.from(e?.photoUrls ?? const <String>[]);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _priceController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickPhotos() async {
    setState(() => _uploadingPhotos = true);
    try {
      final List<XFile> picked = await _picker.pickMultiImage(
        maxWidth: 900,
        maxHeight: 900,
        imageQuality: 82,
      );
      final MarketplaceRepository repo = ref.read(
        marketplaceRepositoryProvider,
      );
      for (final XFile file in picked.take(4)) {
        final Uint8List bytes = await file.readAsBytes();
        final String url = await repo.uploadProductPhoto(
          bytes: bytes,
          extension: file.name.toLowerCase().endsWith('.png') ? 'png' : 'jpg',
          mimeType: file.name.toLowerCase().endsWith('.png')
              ? 'image/png'
              : 'image/jpeg',
        );
        _photoUrls.add(url);
      }
      if (mounted) {
        setState(() {});
      }
    } finally {
      if (mounted) {
        setState(() => _uploadingPhotos = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final String currencyCode = ref.watch(userPreferencesProvider).currencyCode;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final double inset = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.xl + inset,
        ),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                widget.existing == null
                    ? 'Create Marketplace Listing'
                    : 'Edit Listing',
                style: textTheme.headlineSmall,
              ),
              const SizedBox(height: AppSpacing.md),
              OutlinedButton.icon(
                onPressed: _uploadingPhotos ? null : _pickPhotos,
                icon: const Icon(Icons.add_photo_alternate_outlined),
                label: Text(
                  _uploadingPhotos
                      ? 'Adding photos...'
                      : 'Upload Product Photos (${_photoUrls.length})',
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<MarketplaceCategory>(
                isExpanded: true,
                initialValue: _category,
                items: MarketplaceCategory.values.map((MarketplaceCategory c) {
                  return DropdownMenuItem<MarketplaceCategory>(
                    value: c,
                    child: Text(c.label, overflow: TextOverflow.ellipsis),
                  );
                }).toList(),
                onChanged: (MarketplaceCategory? v) {
                  if (v != null) {
                    setState(() => _category = v);
                  }
                },
              ),
              const SizedBox(height: AppSpacing.md),
              UniSphereTextField(
                label: 'Product Title',
                controller: _titleController,
                hintText: 'Introduction to Algorithms (4th Ed.)',
                validator: (String? v) =>
                    Validators.requiredText(v, fieldName: 'Title'),
              ),
              const SizedBox(height: AppSpacing.md),
              UniSphereTextField(
                label: 'Price ($currencyCode)',
                controller: _priceController,
                hintText: '35.00',
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                validator: (String? v) {
                  final double? p = double.tryParse((v ?? '').trim());
                  if (p == null || p < 0) {
                    return 'Enter a valid price (0 or higher).';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.md),
              UniSphereTextField(
                label: 'Product Description',
                controller: _descriptionController,
                hintText: 'Condition, edition, pickup location on campus...',
                maxLines: 3,
                validator: (String? v) =>
                    Validators.requiredText(v, fieldName: 'Description'),
              ),
              const SizedBox(height: AppSpacing.lg),
              UniSphereButton(
                label: widget.existing == null
                    ? 'Publish Listing'
                    : 'Update Listing',
                icon: Icons.check_rounded,
                isLoading: _saving,
                expand: true,
                onPressed: () async {
                  if (!(_formKey.currentState?.validate() ?? false)) {
                    return;
                  }
                  setState(() => _saving = true);
                  try {
                    final MarketplaceRepository repo = ref.read(
                      marketplaceRepositoryProvider,
                    );
                    await ref
                        .read(marketplaceListingsProvider.notifier)
                        .saveListing(
                          MarketplaceListingEntity(
                            id: widget.existing?.id ?? _uuid.v4(),
                            sellerId: repo.activeUserId,
                            sellerName: repo.activeUserName,
                            title: _titleController.text.trim(),
                            description: _descriptionController.text.trim(),
                            price: double.parse(_priceController.text.trim()),
                            currencyCode: currencyCode,
                            category: _category,
                            photoUrls: _photoUrls,
                            isSold: widget.existing?.isSold ?? false,
                            createdAt:
                                widget.existing?.createdAt ?? DateTime.now(),
                          ),
                        );
                    if (context.mounted) {
                      Navigator.of(context).pop();
                    }
                  } finally {
                    if (mounted) {
                      setState(() => _saving = false);
                    }
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
