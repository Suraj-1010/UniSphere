import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:unisphere/app/frame/app_frame.dart';
import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/utils/ui_feedback.dart';
import 'package:unisphere/core/utils/validators.dart';
import 'package:unisphere/core/widgets/adaptive_sheet.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/core/widgets/unisphere_empty_state.dart';
import 'package:unisphere/core/widgets/unisphere_text_field.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';
import 'package:unisphere/features/social/domain/social_entities.dart';
import 'package:unisphere/features/social/presentation/providers/social_providers.dart';
import 'package:unisphere/features/social/presentation/widgets/ink_picker.dart';
import 'package:unisphere/features/social/presentation/widgets/sample_campus_controls.dart';

/// Course and club servers, each with its own channels.
class SpacesScreen extends ConsumerWidget {
  const SpacesScreen({super.key});

  Future<void> _create(BuildContext context) async {
    final String? id = await showAdaptiveSheet<String>(
      context,
      builder: (_) => const _SpaceComposer(),
    );
    if (id != null && context.mounted) {
      context.push(AppRoutes.spacePath(id)).ignore();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<SpaceEntity>> value = ref.watch(spacesProvider);
    final List<SpaceEntity> spaces = value.value ?? const <SpaceEntity>[];
    final String me = ref.watch(communityRepositoryProvider).activeUserId;
    final List<SpaceEntity> mine = spaces
        .where((SpaceEntity s) => s.isMember(me))
        .toList();
    final List<SpaceEntity> others = spaces
        .where((SpaceEntity s) => !s.isMember(me))
        .toList();

    return Scaffold(
      appBar: AppBar(
        leading: appBarFallbackLeading(context, AppRoutes.community),
        title: const Text('Spaces'),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TextButton.icon(
              onPressed: () => _create(context),
              icon: const Icon(Icons.add_rounded, size: 20),
              label: const Text('New space'),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1040),
            child: RefreshIndicator(
              onRefresh: () => ref.refresh(spacesProvider.future),
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: <Widget>[
                  if (spaces.isEmpty)
                    SliverToBoxAdapter(
                      child: value.isLoading
                          ? const Padding(
                              padding: EdgeInsets.all(AppSpacing.xxl),
                              child: Center(child: CircularProgressIndicator()),
                            )
                          : Column(
                              children: <Widget>[
                                UniSphereEmptyState(
                                  icon: Icons.tag_rounded,
                                  title: 'Give your class a home',
                                  description:
                                      'A space has channels for chat, doubts and resources. Start one for a course, club or study group.',
                                  actionLabel: 'Create a space',
                                  onAction: () => _create(context),
                                ),
                                const LoadSampleCampusButton(),
                              ],
                            ),
                    ),
                  ..._section(context, 'Your spaces', mine),
                  ..._section(context, 'Discover', others),
                  const SliverToBoxAdapter(
                    child: SizedBox(height: AppSpacing.xxl),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static List<Widget> _section(
    BuildContext context,
    String title,
    List<SpaceEntity> spaces,
  ) {
    if (spaces.isEmpty) {
      return const <Widget>[];
    }
    return <Widget>[
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        sliver: SliverToBoxAdapter(
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        sliver: SliverGrid.builder(
          gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 480,
            // Grows with the reader's text size.
            mainAxisExtent: 44 + MediaQuery.textScalerOf(context).scale(66),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
          ),
          itemCount: spaces.length,
          itemBuilder: (_, int i) => _SpaceCard(spaces[i]),
        ),
      ),
    ];
  }
}

/// The space's emoji on its own ink.
class SpaceBadge extends StatelessWidget {
  const SpaceBadge(this.space, {this.size = 52, super.key});

  final SpaceEntity space;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: AppColors.storyGradient(space.ink),
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Text(
        space.emoji,
        textScaler: TextScaler.noScaling,
        style: TextStyle(fontSize: size * 0.46),
      ),
    ),
  );
}

class _SpaceCard extends StatelessWidget {
  const _SpaceCard(this.space);

  final SpaceEntity space;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final int n = space.members.length;
    return UniSphereCard(
      onTap: () => context.push(AppRoutes.spacePath(space.id)),
      child: Row(
        children: <Widget>[
          SpaceBadge(space),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  space.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleMedium,
                ),
                if (space.description.isNotEmpty)
                  Text(
                    space.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodyMedium,
                  ),
                Text(
                  n == 1 ? '1 member' : '$n members',
                  style: text.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SpaceComposer extends ConsumerStatefulWidget {
  const _SpaceComposer();

  @override
  ConsumerState<_SpaceComposer> createState() => _SpaceComposerState();
}

class _SpaceComposerState extends ConsumerState<_SpaceComposer> {
  static const List<String> _emojis = <String>[
    '📚',
    '🧪',
    '💻',
    '📐',
    '🎨',
    '🎸',
    '⚽',
    '🌍',
    '🚀',
    '☕',
  ];

  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _name = TextEditingController();
  final TextEditingController _description = TextEditingController();
  String _emoji = _emojis.first;
  int _ink = 0;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (!(_form.currentState?.validate() ?? false)) {
      return;
    }
    setState(() => _busy = true);
    String? id;
    await guardUi(context, () async {
      id = await ref.read(spacesProvider.notifier).create(
            name: _name.text,
            description: _description.text,
            emoji: _emoji,
            ink: _ink,
          );
    });
    if (!mounted) {
      return;
    }
    if (id != null) {
      Navigator.of(context).pop(id);
    } else {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _form,
      child: SheetBody(
        title: 'New space',
        description: 'Starts with #general, #doubts and #resources.',
        children: <Widget>[
          UniSphereTextField(
            label: 'Name',
            controller: _name,
            hintText: 'Calculus II, Section B',
            validator: (String? v) => Validators.requiredText(
              v,
              fieldName: 'Name',
              maxLength: 60,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          UniSphereTextField(
            label: 'What is it for?',
            controller: _description,
            hintText: 'Weekly problem sets and exam prep',
            maxLines: 2,
            validator: (String? v) => Validators.optionalMaxLength(
              v,
              fieldName: 'Description',
              maxLength: 300,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (final String e in _emojis)
                ChoiceChip(
                  showCheckmark: false,
                  label: Text(e, style: const TextStyle(fontSize: 18)),
                  selected: _emoji == e,
                  onSelected: (_) => setState(() => _emoji = e),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          InkPicker(
            value: _ink,
            onChanged: (int i) => setState(() => _ink = i),
          ),
          const SizedBox(height: AppSpacing.md),
          UniSphereButton(
            label: 'Create space',
            expand: true,
            isLoading: _busy,
            onPressed: _create,
          ),
        ],
      ),
    );
  }
}
