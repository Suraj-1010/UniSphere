import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:unisphere/app/frame/app_frame.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/utils/responsive_layout.dart';
import 'package:unisphere/core/utils/ui_feedback.dart';
import 'package:unisphere/core/widgets/adaptive_sheet.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/core/widgets/unisphere_error_state.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';
import 'package:unisphere/features/community/presentation/widgets/chat_panel.dart';
import 'package:unisphere/features/share/share_sheet.dart';
import 'package:unisphere/features/social/domain/social_entities.dart';
import 'package:unisphere/features/social/domain/social_repository.dart';
import 'package:unisphere/features/social/presentation/providers/social_providers.dart';
import 'package:unisphere/features/social/presentation/screens/spaces_screen.dart';
import 'package:unisphere/shared/models/social_models.dart';
import 'package:unisphere/shared/widgets/moderation_sheets.dart';
import 'package:unisphere/shared/widgets/person_avatar.dart';
import 'package:uuid/uuid.dart';

/// Inside a space: channels in a strip on phones, in a list on wide screens.
class SpaceDetailScreen extends ConsumerStatefulWidget {
  const SpaceDetailScreen({required this.spaceId, super.key});

  final String spaceId;

  @override
  ConsumerState<SpaceDetailScreen> createState() => _SpaceDetailScreenState();
}

class _SpaceDetailScreenState extends ConsumerState<SpaceDetailScreen> {
  String? _channelId;

  Future<void> _addChannel(int position) async {
    final TextEditingController name = TextEditingController();
    await showAdaptiveSheet<void>(
      context,
      maxWidth: 420,
      builder: (BuildContext sheet) => SheetBody(
        title: 'New channel',
        description: 'Short and lower-case, like "exam-prep".',
        children: <Widget>[
          TextField(
            controller: name,
            autofocus: true,
            maxLength: 40,
            decoration: const InputDecoration(prefixText: '# '),
          ),
          const SizedBox(height: AppSpacing.sm),
          UniSphereButton(
            label: 'Add channel',
            expand: true,
            onPressed: () async {
              final String slug = SpaceChannelEntity.slug(name.text);
              if (slug.isEmpty) {
                showMessage(sheet, 'Use some letters or numbers');
                return;
              }
              final bool added = await guardUi(
                sheet,
                () => ref.read(socialRepositoryProvider).createChannel(
                      SpaceChannelEntity(
                        id: const Uuid().v4(),
                        spaceId: widget.spaceId,
                        name: slug,
                        position: position,
                      ),
                    ),
              );
              if (added) {
                ref.invalidate(spaceChannelsProvider(widget.spaceId));
                if (sheet.mounted) {
                  Navigator.of(sheet).pop();
                }
              }
            },
          ),
        ],
      ),
    );
    // The closing animation still shows the field for a moment.
    Future<void>.delayed(const Duration(seconds: 1), name.dispose).ignore();
  }

  void _showMembers(SpaceEntity space) {
    showAdaptiveSheet<void>(
      context,
      maxWidth: 420,
      builder: (BuildContext sheet) => SheetBody(
        title: 'Members',
        children: <Widget>[
          for (final MapEntry<String, String> m in space.members.entries)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: PersonAvatar(userId: m.key, name: m.value, radius: 18),
              title: Text(m.value),
              subtitle: m.key == space.ownerId ? const Text('Owner') : null,
              onTap: () {
                Navigator.of(sheet).pop();
                context.push(AppRoutes.personPath(m.key));
              },
            ),
        ],
      ),
    ).ignore();
  }

  Future<void> _delete(SpaceEntity space) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext d) => AlertDialog(
        title: Text('Delete ${space.name}?'),
        content: const Text(
          'All its channels and messages are deleted for everyone. This cannot be undone.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(d).pop(false),
            child: const Text('Keep space'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(d).pop(true),
            child: const Text('Delete space'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    final GoRouter router = GoRouter.of(context);
    if (await guardUi(
      context,
      () => ref.read(spacesProvider.notifier).remove(space.id),
      success: 'Space deleted',
    )) {
      router.go(AppRoutes.spaces);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<SpaceEntity>> value = ref.watch(spacesProvider);
    final SpaceEntity? space = (value.value ?? const <SpaceEntity>[])
        .where((SpaceEntity s) => s.id == widget.spaceId)
        .firstOrNull;
    final Widget? leading = appBarFallbackLeading(context, AppRoutes.spaces);
    if (space == null) {
      return Scaffold(
        appBar: AppBar(leading: leading, title: const Text('Space')),
        body: value.isLoading
            ? const Center(child: CircularProgressIndicator())
            : UniSphereErrorState(
                title: 'This space is not available',
                message: 'It may have been deleted.',
                retryLabel: 'Back to spaces',
                onRetry: () => context.go(AppRoutes.spaces),
              ),
      );
    }

    final String me = ref.watch(communityRepositoryProvider).activeUserId;
    final bool isMember = space.isMember(me);
    final bool isOwner = space.ownerId == me;

    return Scaffold(
      appBar: AppBar(
        leading: leading,
        titleSpacing: 4,
        title: Row(
          children: <Widget>[
            SpaceBadge(space, size: 34),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                space.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: <Widget>[
          PopupMenuButton<VoidCallback>(
            tooltip: 'Space options',
            onSelected: (VoidCallback action) => action(),
            itemBuilder: (_) => <PopupMenuEntry<VoidCallback>>[
              PopupMenuItem<VoidCallback>(
                value: () => _showMembers(space),
                child: Text('Members (${space.members.length})'),
              ),
              PopupMenuItem<VoidCallback>(
                value: () => showShareSheet(
                  context,
                  ShareContent(
                    title: space.name,
                    text: 'Join ${space.name} on UniSphere',
                    route: AppRoutes.spacePath(space.id),
                  ),
                ),
                child: const Text('Invite people'),
              ),
              if (isMember && !isOwner)
                PopupMenuItem<VoidCallback>(
                  value: () => guardUi(
                    context,
                    () => ref.read(spacesProvider.notifier).leave(space.id),
                    success: 'You left ${space.name}',
                  ),
                  child: const Text('Leave space'),
                ),
              if (isOwner)
                PopupMenuItem<VoidCallback>(
                  value: () => _delete(space),
                  child: const Text('Delete space'),
                )
              else
                PopupMenuItem<VoidCallback>(
                  value: () => ModerationSheets.showReportSheet(
                    context,
                    ref,
                    targetType: ReportTargetType.space,
                    targetId: space.id,
                    targetLabel: space.name,
                  ),
                  child: const Text('Report space'),
                ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: isMember
            ? _channels(context, space, isOwner: isOwner)
            : _JoinGate(space),
      ),
    );
  }

  Widget _channels(
    BuildContext context,
    SpaceEntity space, {
    required bool isOwner,
  }) {
    final AsyncValue<List<SpaceChannelEntity>> value = ref.watch(
      spaceChannelsProvider(space.id),
    );
    final List<SpaceChannelEntity> channels =
        value.value ?? const <SpaceChannelEntity>[];
    if (channels.isEmpty) {
      return Center(
        child: value.hasError
            ? UniSphereErrorState(
                title: 'Channels did not load',
                message: 'Check your connection and try again.',
                onRetry: () => ref.invalidate(spaceChannelsProvider(space.id)),
              )
            : const CircularProgressIndicator(),
      );
    }
    final SpaceChannelEntity current = channels.firstWhere(
      (SpaceChannelEntity c) => c.id == _channelId,
      orElse: () => channels.first,
    );
    void open(SpaceChannelEntity c) => setState(() => _channelId = c.id);
    final Widget chat = _ChannelView(
      current,
      canModerate: isOwner,
      key: ValueKey<String>(current.id),
    );
    final ColorScheme scheme = Theme.of(context).colorScheme;

    if (ResponsiveLayout.screenWidthOf(context) >= 760) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            width: 232,
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.sm),
              children: <Widget>[
                if (space.description.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                    child: Text(
                      space.description,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                for (final SpaceChannelEntity c in channels)
                  ListTile(
                    dense: true,
                    minTileHeight: 44,
                    selected: c.id == current.id,
                    selectedTileColor: scheme.surfaceContainerHighest,
                    selectedColor: scheme.onSurface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    ),
                    leading: const Icon(Icons.tag_rounded, size: 18),
                    horizontalTitleGap: 8,
                    title: Text(
                      c.name,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    onTap: () => open(c),
                  ),
                if (isOwner)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => _addChannel(channels.length),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Add channel'),
                    ),
                  ),
              ],
            ),
          ),
          const VerticalDivider(width: 1),
          Expanded(child: chat),
        ],
      );
    }

    return Column(
      children: <Widget>[
        SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: <Widget>[
              for (final SpaceChannelEntity c in channels)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Center(
                    child: ChoiceChip(
                      showCheckmark: false,
                      label: Text('#${c.name}'),
                      selected: c.id == current.id,
                      onSelected: (_) => open(c),
                    ),
                  ),
                ),
              if (isOwner)
                IconButton(
                  tooltip: 'Add channel',
                  onPressed: () => _addChannel(channels.length),
                  icon: const Icon(Icons.add_rounded),
                ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(child: chat),
      ],
    );
  }
}

class _ChannelView extends ConsumerWidget {
  const _ChannelView(this.channel, {required this.canModerate, super.key});

  final SpaceChannelEntity channel;
  final bool canModerate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<ChatMessageEntity>> value = ref.watch(
      channelMessagesProvider(channel.id),
    );
    return ChatPanel(
      messages: value.value ?? const <ChatMessageEntity>[],
      isLoading: value.isLoading,
      isGroup: true,
      canModerate: canModerate,
      actions: _ChannelActions(ref, channel.id),
      emptyText: channel.topic.isEmpty
          ? 'This is the start of #${channel.name}.'
          : '${channel.topic}.',
      hintText: 'Message #${channel.name}',
    );
  }
}

class _ChannelActions implements ChatActions {
  const _ChannelActions(this._ref, this._channelId);

  final WidgetRef _ref;
  final String _channelId;

  Future<void> _change(
    Future<void> Function(SocialRepository repo) action,
  ) async {
    await action(_ref.read(socialRepositoryProvider));
    _ref.invalidate(channelMessagesProvider(_channelId));
  }

  @override
  Future<void> send(String body, {String? replyToId, String? imageUrl}) =>
      _change(
        (SocialRepository r) => r.sendChannelMessage(
          channelId: _channelId,
          body: body,
          replyToId: replyToId,
          imageUrl: imageUrl,
        ),
      );

  @override
  Future<void> edit(String messageId, String body) =>
      _change((SocialRepository r) => r.editChannelMessage(messageId, body));

  @override
  Future<void> delete(String messageId) =>
      _change((SocialRepository r) => r.deleteChannelMessage(messageId));

  @override
  Future<void> react(String messageId, String? emoji) => _change(
    (SocialRepository r) => r.reactToChannelMessage(messageId, emoji),
  );
}

class _JoinGate extends ConsumerWidget {
  const _JoinGate(this.space);

  final SpaceEntity space;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme text = Theme.of(context).textTheme;
    final int n = space.members.length;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Column(
            children: <Widget>[
              SpaceBadge(space, size: 88),
              const SizedBox(height: AppSpacing.md),
              Text(
                space.name,
                textAlign: TextAlign.center,
                style: text.headlineSmall,
              ),
              if (space.description.isNotEmpty) ...<Widget>[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  space.description,
                  textAlign: TextAlign.center,
                  style: text.bodyLarge,
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Run by ${space.ownerName} · ${n == 1 ? '1 member' : '$n members'}',
                textAlign: TextAlign.center,
                style: text.bodySmall,
              ),
              const SizedBox(height: AppSpacing.lg),
              UniSphereButton(
                label: 'Join space',
                expand: true,
                onPressed: () => guardUi(
                  context,
                  () => ref.read(spacesProvider.notifier).join(space.id),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
