import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:unisphere/app/frame/app_frame.dart';
import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/utils/date_time_formatter.dart';
import 'package:unisphere/core/utils/responsive_layout.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/core/widgets/unisphere_empty_state.dart';
import 'package:unisphere/features/community/domain/community_repository.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';
import 'package:unisphere/features/community/presentation/widgets/campus_identity.dart';
import 'package:unisphere/features/community/presentation/widgets/chat_identity_sheet.dart';
import 'package:unisphere/features/community/presentation/widgets/chat_panel.dart';
import 'package:unisphere/features/community/presentation/widgets/new_chat_sheet.dart';
import 'package:unisphere/shared/models/social_models.dart';
import 'package:unisphere/shared/widgets/person_avatar.dart';
import 'package:unisphere/shared/widgets/status_badge.dart';

export 'package:unisphere/features/community/presentation/widgets/campus_identity.dart'
    show CampusIdentityDisplay, CampusRoleBadge;

/// Content width from which the inbox and a conversation sit side by side.
const double _twoPaneWidth = 840;

/// Student & Teacher inbox, also used by Skill Exchange and Marketplace. On
/// wide screens the open conversation is shown next to the list.
class InboxScreen extends ConsumerStatefulWidget {
  const InboxScreen({this.initialConversationId, super.key});

  final String? initialConversationId;

  @override
  ConsumerState<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends ConsumerState<InboxScreen> {
  late String? _selectedId = widget.initialConversationId;

  @override
  void didUpdateWidget(InboxScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialConversationId != widget.initialConversationId) {
      _selectedId = widget.initialConversationId;
    }
  }

  void _open(String conversationId, {required bool twoPane}) {
    if (twoPane) {
      setState(() => _selectedId = conversationId);
    } else {
      context.push(AppRoutes.chatThreadPath(conversationId));
    }
  }

  Future<void> _newChat({required bool twoPane}) async {
    final String? createdId = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const NewCampusChatSheet(),
    );
    if (mounted && createdId != null) {
      _open(createdId, twoPane: twoPane);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool twoPane =
        ResponsiveLayout.screenWidthOf(context) >= _twoPaneWidth;
    final Widget list = _InboxList(
      selectedId: twoPane ? _selectedId : null,
      onOpen: (String id) => _open(id, twoPane: twoPane),
    );

    return Scaffold(
      appBar: AppBar(
        leading: appBarFallbackLeading(context, AppRoutes.community),
        title: const Text('Messages'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Start New Chat',
            onPressed: () => _newChat(twoPane: twoPane),
            icon: const Icon(Icons.maps_ugc_outlined),
          ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: twoPane
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _newChat(twoPane: twoPane),
              icon: const Icon(Icons.add_comment_rounded),
              label: const Text('New Chat'),
            ),
      body: SafeArea(
        child: twoPane
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  SizedBox(width: 340, child: list),
                  const VerticalDivider(width: 1),
                  Expanded(
                    child: _selectedId == null
                        ? const Center(
                            child: UniSphereEmptyState(
                              icon: Icons.chat_bubble_outline_rounded,
                              title: 'Pick a conversation',
                              description:
                                  'Your messages will open here, next to your inbox.',
                            ),
                          )
                        : Column(
                            children: <Widget>[
                              _ThreadHeader(_selectedId!),
                              const Divider(),
                              Expanded(
                                child: _ConversationView(
                                  _selectedId!,
                                  key: ValueKey<String>(_selectedId!),
                                ),
                              ),
                            ],
                          ),
                  ),
                ],
              )
            : Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: list,
                ),
              ),
      ),
    );
  }
}

class _InboxList extends ConsumerStatefulWidget {
  const _InboxList({required this.selectedId, required this.onOpen});

  final String? selectedId;
  final ValueChanged<String> onOpen;

  @override
  ConsumerState<_InboxList> createState() => _InboxListState();
}

class _InboxListState extends ConsumerState<_InboxList> {
  InboxRoleFilter _filter = InboxRoleFilter.all;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final CommunityRepository me = ref.watch(communityRepositoryProvider);
    final AsyncValue<List<ConversationEntity>> value = ref.watch(
      conversationsProvider,
    );
    final List<ConversationEntity> all =
        value.value ?? const <ConversationEntity>[];
    final String query = _query.trim().toLowerCase();
    final List<ConversationEntity> visible = all.where((ConversationEntity c) {
      return _filter.matches(c.peerRoleFor(me.activeUserId)) &&
          (query.isEmpty ||
              c.peerNameFor(me.activeUserId).toLowerCase().contains(query) ||
              (c.contextTitle?.toLowerCase().contains(query) ?? false));
    }).toList();
    final TextTheme text = Theme.of(context).textTheme;

    return CustomScrollView(
      slivers: <Widget>[
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
          sliver: SliverList.list(
            children: <Widget>[
              UniSphereCard(
                padding: const EdgeInsets.fromLTRB(14, 10, 6, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            'My Chat Identity',
                            style: text.titleSmall,
                          ),
                        ),
                        TextButton(
                          onPressed: () => showModalBottomSheet<void>(
                            context: context,
                            isScrollControlled: true,
                            showDragHandle: true,
                            builder: (_) => const ChatIdentitySheet(),
                          ),
                          child: const Text('Edit Identity'),
                        ),
                      ],
                    ),
                    Row(
                      children: <Widget>[
                        PersonAvatar(
                          userId: me.activeUserId,
                          name: me.activeUserName,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: CampusIdentityDisplay(
                            name: me.activeUserName,
                            role: me.activeUserRole,
                            studentId: me.activeUserStudentId,
                            department: me.activeUserDepartment,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (all.length > 5) ...<Widget>[
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  onChanged: (String v) => setState(() => _query = v),
                  decoration: const InputDecoration(
                    hintText: 'Search your chats',
                    isDense: true,
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: 6,
                children: <Widget>[
                  for (final InboxRoleFilter f in InboxRoleFilter.values)
                    ChoiceChip(
                      label: Text(f.label),
                      selected: _filter == f,
                      onSelected: (_) => setState(() => _filter = f),
                    ),
                ],
              ),
            ],
          ),
        ),
        if (visible.isEmpty)
          SliverToBoxAdapter(
            child: value.isLoading && !value.hasValue
                ? const Padding(
                    padding: EdgeInsets.all(AppSpacing.xxl),
                    child: Center(child: CircularProgressIndicator()),
                  )
                : UniSphereEmptyState(
                    icon: Icons.chat_bubble_outline_rounded,
                    title: query.isNotEmpty
                        ? 'No chats match "$_query"'
                        : _filter == InboxRoleFilter.all
                        ? 'No conversations yet'
                        : 'No ${_filter.label.toLowerCase()} chats yet',
                    description:
                        'Start a new chat to message a teacher or a classmate.',
                  ),
          )
        else
          SliverList.builder(
            itemCount: visible.length,
            itemBuilder: (_, int i) => _ConversationTile(
              visible[i],
              myId: me.activeUserId,
              selected: visible[i].id == widget.selectedId,
              onTap: () => widget.onOpen(visible[i].id),
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 96)),
      ],
    );
  }
}

class _ConversationTile extends StatelessWidget {
  const _ConversationTile(
    this.conversation, {
    required this.myId,
    required this.selected,
    required this.onTap,
  });

  final ConversationEntity conversation;
  final String myId;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ConversationEntity c = conversation;
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool unread = c.isUnreadFor(myId);
    final String? topic = (c.contextTitle?.trim().isEmpty ?? true)
        ? null
        : c.contextTitle;

    return Material(
      color: selected ? scheme.surfaceContainerHighest : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              PersonAvatar(
                userId: c.peerIdFor(myId),
                name: c.peerNameFor(myId),
                radius: 23,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          child: CampusIdentityDisplay(
                            name: c.peerNameFor(myId),
                            role: c.peerRoleFor(myId),
                            studentId: c.peerStudentIdFor(myId),
                            department: c.peerDepartmentFor(myId),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          DateTimeFormatter.timeAgo(c.activityAt),
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                    if (topic != null ||
                        c.contextType != ConversationContextType.direct)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 2,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: <Widget>[
                            if (c.contextType != ConversationContextType.direct)
                              StatusBadge(
                                label: c.contextType.label,
                                color: scheme.primary,
                              ),
                            if (topic != null)
                              Text(
                                topic,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelMedium,
                              ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 4),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            c.lastMessagePreview == null
                                ? 'Say hello'
                                : c.lastMessageSenderId == myId
                                ? 'You: ${c.lastMessagePreview}'
                                : c.lastMessagePreview!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: unread ? scheme.onSurface : null,
                              fontWeight: unread ? FontWeight.w700 : null,
                            ),
                          ),
                        ),
                        if (unread)
                          Semantics(
                            label: 'Unread',
                            child: Container(
                              width: 10,
                              height: 10,
                              margin: const EdgeInsets.only(left: 8),
                              decoration: const BoxDecoration(
                                color: AppColors.coral,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One conversation. Shown inside the two-pane inbox when there is room.
class ChatThreadScreen extends ConsumerWidget {
  const ChatThreadScreen({required this.conversationId, super.key});

  final String conversationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ResponsiveLayout.screenWidthOf(context) >= _twoPaneWidth) {
      return InboxScreen(initialConversationId: conversationId);
    }
    final ConversationEntity? conversation = _find(ref, conversationId);
    final String me = ref.watch(communityRepositoryProvider).activeUserId;
    final bool tall =
        conversation != null &&
        (conversation.peerRoleFor(me).isStudent ||
            conversation.contextTitle != null);
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: tall ? 74 : kToolbarHeight,
        titleSpacing: 0,
        leading: appBarFallbackLeading(context, AppRoutes.messages),
        title: _ThreadHeader(conversationId),
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: _ConversationView(conversationId),
          ),
        ),
      ),
    );
  }
}

ConversationEntity? _find(WidgetRef ref, String id) {
  for (final ConversationEntity c
      in ref.watch(conversationsProvider).value ??
          const <ConversationEntity>[]) {
    if (c.id == id) {
      return c;
    }
  }
  return null;
}

class _ThreadHeader extends ConsumerWidget {
  const _ThreadHeader(this.conversationId);

  final String conversationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ConversationEntity? c = _find(ref, conversationId);
    if (c == null) {
      return const Text('Conversation');
    }
    final String me = ref.watch(communityRepositoryProvider).activeUserId;
    final String? topic = (c.contextTitle?.trim().isEmpty ?? true)
        ? null
        : c.contextTitle;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => context.push(AppRoutes.personPath(c.peerIdFor(me))),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: <Widget>[
            PersonAvatar(
              userId: c.peerIdFor(me),
              name: c.peerNameFor(me),
              radius: 19,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  CampusIdentityDisplay(
                    name: c.peerNameFor(me),
                    role: c.peerRoleFor(me),
                    studentId: c.peerStudentIdFor(me),
                    department: c.peerDepartmentFor(me),
                  ),
                  if (topic != null && c.peerRoleFor(me).isTeacher)
                    Text(
                      topic,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConversationView extends ConsumerWidget {
  const _ConversationView(this.conversationId, {super.key});

  final String conversationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final CommunityRepository repo = ref.watch(communityRepositoryProvider);
    final AsyncValue<List<ChatMessageEntity>> value = ref.watch(
      chatMessagesProvider(conversationId),
    );
    final List<ChatMessageEntity> messages =
        value.value ?? const <ChatMessageEntity>[];
    final ConversationEntity? conversation = _find(ref, conversationId);

    if (conversation?.isUnreadFor(repo.activeUserId) ?? false) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) {
          ref
              .read(conversationsProvider.notifier)
              .markRead(conversation!)
              .ignore();
        }
      });
    }

    String? status;
    if (repo.isCloudBacked && conversation != null) {
      final int lastMine = messages.lastIndexWhere(
        (ChatMessageEntity m) => m.senderId == repo.activeUserId,
      );
      if (lastMine >= 0) {
        status =
            conversation.isSeenByPeer(messages[lastMine], repo.activeUserId)
            ? 'Seen'
            : 'Sent';
      }
    }

    return ChatPanel(
      messages: messages,
      isLoading: value.isLoading,
      actions: _DirectChatActions(ref, conversationId),
      lastSentStatus: status,
      emptyText: 'Nothing here yet. Say hello!',
      hintText: 'Message',
    );
  }
}

class _DirectChatActions implements ChatActions {
  const _DirectChatActions(this._ref, this._conversationId);

  final WidgetRef _ref;
  final String _conversationId;

  Future<void> _change(
    Future<void> Function(CommunityRepository repo) action,
  ) async {
    await action(_ref.read(communityRepositoryProvider));
    _ref
      ..invalidate(chatMessagesProvider(_conversationId))
      // The inbox shows the latest message, which may just have changed.
      ..invalidate(conversationsProvider);
  }

  @override
  Future<void> send(String body, {String? replyToId, String? imageUrl}) => _ref
      .read(conversationsProvider.notifier)
      .sendMessage(
        conversationId: _conversationId,
        body: body,
        replyToId: replyToId,
        imageUrl: imageUrl,
      );

  @override
  Future<void> edit(String messageId, String body) =>
      _change((CommunityRepository r) => r.editMessage(messageId, body));

  @override
  Future<void> delete(String messageId) =>
      _change((CommunityRepository r) => r.deleteMessage(messageId));

  @override
  Future<void> react(String messageId, String? emoji) =>
      _change((CommunityRepository r) => r.reactToMessage(messageId, emoji));
}
