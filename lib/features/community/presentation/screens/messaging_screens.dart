import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/utils/date_time_formatter.dart';
import 'package:unisphere/core/utils/responsive_layout.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/core/widgets/unisphere_empty_state.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';
import 'package:unisphere/shared/models/social_models.dart';
import 'package:unisphere/shared/widgets/status_badge.dart';

/// Unified student messaging inbox for Skill Exchange, Marketplace, and Direct
/// Peer chats.
class InboxScreen extends ConsumerWidget {
  const InboxScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<ConversationEntity> conversations =
        ref.watch(conversationsProvider).value ?? const <ConversationEntity>[];
    final String myUserId = ref.watch(communityRepositoryProvider).activeUserId;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Messages')),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: conversations.isEmpty
                ? const Center(
                    child: UniSphereEmptyState(
                      icon: Icons.chat_bubble_outline_rounded,
                      title: 'No conversations yet',
                      description:
                          'Start a conversation from a Skill Exchange match or a Student Marketplace listing.',
                    ),
                  )
                : ListView.builder(
                    padding: ResponsiveLayout.horizontalPagePadding(context)
                        .add(
                          const EdgeInsets.symmetric(vertical: AppSpacing.md),
                        ),
                    itemCount: conversations.length,
                    itemBuilder: (BuildContext context, int index) {
                      final ConversationEntity conv = conversations[index];
                      final String peerName = conv.peerNameFor(myUserId);

                      return Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: UniSphereCard(
                          onTap: () => context.push(
                            AppRoutes.chatThreadPath(conv.id),
                          ),
                          child: Row(
                            children: <Widget>[
                              CircleAvatar(
                                backgroundColor: Theme.of(
                                  context,
                                ).colorScheme.primaryContainer,
                                child: Text(
                                  peerName.isNotEmpty
                                      ? peerName[0].toUpperCase()
                                      : 'S',
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Row(
                                      children: <Widget>[
                                        Expanded(
                                          child: Text(
                                            peerName,
                                            style: textTheme.titleSmall,
                                          ),
                                        ),
                                        StatusBadge(
                                          label: conv.contextType.label,
                                          color: AppColors.primaryIndigo,
                                        ),
                                      ],
                                    ),
                                    if (conv.contextTitle != null) ...<Widget>[
                                      const SizedBox(height: 2),
                                      Text(
                                        conv.contextTitle!,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.labelMedium,
                                      ),
                                    ],
                                    const SizedBox(height: 2),
                                    Text(
                                      conv.lastMessagePreview ??
                                          'Tap to send the first message...',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Text(
                                DateTimeFormatter.formatShortDateTime(
                                  conv.updatedAt,
                                ),
                                style: textTheme.bodySmall?.copyWith(
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ),
      ),
    );
  }
}

/// Active 1:1 chat thread screen for Skill Exchange & Buyer-Seller messaging.
class ChatThreadScreen extends ConsumerStatefulWidget {
  const ChatThreadScreen({
    required this.conversationId,
    super.key,
  });

  final String conversationId;

  @override
  ConsumerState<ChatThreadScreen> createState() => _ChatThreadScreenState();
}

class _ChatThreadScreenState extends ConsumerState<ChatThreadScreen> {
  final TextEditingController _messageController = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final String text = _messageController.text.trim();
    if (text.isEmpty || _sending) {
      return;
    }
    setState(() => _sending = true);
    try {
      await ref.read(conversationsProvider.notifier).sendMessage(
            conversationId: widget.conversationId,
            body: text,
          );
      _messageController.clear();
    } finally {
      if (mounted) {
        setState(() => _sending = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final String myId = ref.watch(communityRepositoryProvider).activeUserId;
    final List<ConversationEntity> convs =
        ref.watch(conversationsProvider).value ?? const <ConversationEntity>[];
    ConversationEntity? conv;
    for (final ConversationEntity c in convs) {
      if (c.id == widget.conversationId) {
        conv = c;
        break;
      }
    }

    final List<ChatMessageEntity> messages =
        ref.watch(chatMessagesProvider(widget.conversationId)).value ??
        const <ChatMessageEntity>[];
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(conv?.peerNameFor(myId) ?? 'Conversation'),
            if (conv?.contextTitle != null)
              Text(conv!.contextTitle!, style: textTheme.bodySmall),
          ],
        ),
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              children: <Widget>[
                Expanded(
                  child: messages.isEmpty
                      ? Center(
                          child: Text(
                            'Say hello to start coordinating safely on UniSphere.',
                            style: textTheme.bodyMedium,
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          itemCount: messages.length,
                          itemBuilder: (BuildContext context, int index) {
                            final ChatMessageEntity m = messages[index];
                            final bool isMine = m.senderId == myId;

                            return Align(
                              alignment: isMine
                                  ? Alignment.centerRight
                                  : Alignment.centerLeft,
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 320,
                                ),
                                child: Container(
                                  margin: const EdgeInsets.only(
                                    bottom: AppSpacing.xs,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.md,
                                    vertical: AppSpacing.sm,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isMine
                                        ? scheme.primary
                                        : scheme.surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(
                                      AppSpacing.radiusMd,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        m.body,
                                        style: textTheme.bodyMedium?.copyWith(
                                          color: isMine
                                              ? scheme.onPrimary
                                              : scheme.onSurface,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        DateTimeFormatter.formatShortDateTime(
                                          m.createdAt,
                                        ),
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: isMine
                                              ? scheme.onPrimary.withValues(
                                                  alpha: 0.75,
                                                )
                                              : scheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          controller: _messageController,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _send(),
                          decoration: const InputDecoration(
                            hintText: 'Write a message...',
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      IconButton.filled(
                        tooltip: 'Send message',
                        onPressed: _sending ? null : _send,
                        icon: const Icon(Icons.send_rounded),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
