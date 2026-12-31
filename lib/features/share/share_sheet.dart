import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/utils/ui_feedback.dart';
import 'package:unisphere/core/widgets/adaptive_sheet.dart';
import 'package:unisphere/features/community/domain/community_repository.dart';
import 'package:unisphere/features/community/domain/entities/community_entities.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';
import 'package:unisphere/features/community/presentation/widgets/post_composer.dart';
import 'package:unisphere/features/share/share_links.dart';
import 'package:unisphere/shared/models/social_models.dart';
import 'package:unisphere/shared/widgets/person_avatar.dart';
import 'package:uuid/uuid.dart';

/// Something a student can share: a post, an event, a bite or a space.
class ShareContent {
  const ShareContent({
    required this.title,
    required this.text,
    required this.route,
  }) : post = null;

  ShareContent.post(CommunityPostEntity this.post)
    : title = post.headline,
      text = <String>[
        if (post.title.isNotEmpty) post.title,
        if (post.body.isNotEmpty) post.body,
        '${post.authorName} on UniSphere',
      ].join('\n\n'),
      route = '/community/post/${post.id}';

  final String title;
  final String text;

  /// Where a link should open.
  final String route;
  final CommunityPostEntity? post;
}

Future<void> showShareSheet(BuildContext context, ShareContent content) {
  return showAdaptiveSheet<void>(
    context,
    maxWidth: 440,
    builder: (_) => _ShareSheet(content, hostContext: context),
  );
}

class _ShareSheet extends ConsumerStatefulWidget {
  const _ShareSheet(this.content, {required this.hostContext});

  final ShareContent content;

  /// The page underneath, which stays when this sheet closes.
  final BuildContext hostContext;

  @override
  ConsumerState<_ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends ConsumerState<_ShareSheet> {
  final Set<String> _sentTo = <String>{};

  String get _textWithLink => <String>[
    widget.content.text,
    ?ShareLinks.forRoute(ref, widget.content.route),
  ].join('\n\n');

  Future<void> _sendTo(ConversationEntity chat) async {
    final CommunityPostEntity? post = widget.content.post;
    final bool sent = await guardUi(
      context,
      () => ref.read(conversationsProvider.notifier).sendMessage(
            conversationId: chat.id,
            body: post == null ? _textWithLink : '',
            sharedPostId: post?.id,
          ),
    );
    if (sent && mounted) {
      setState(() => _sentTo.add(chat.id));
    }
  }

  Future<void> _repost(CommunityPostEntity post) async {
    final CommunityRepository me = ref.read(communityRepositoryProvider);
    Navigator.of(context).pop();
    await guardUi(
      widget.hostContext,
      () => ref.read(communityPostsProvider.notifier).createPost(
            CommunityPostEntity(
              id: const Uuid().v4(),
              authorId: me.activeUserId,
              authorName: me.activeUserName,
              authorRole: me.activeUserRole,
              category: post.category,
              title: '',
              body: '',
              isRepost: true,
              // Reposting a plain repost shares the original.
              repostOfId: post.isPlainRepost ? post.repostOfId : post.id,
              createdAt: DateTime.now(),
            ),
          ),
      success: 'Reposted',
    );
  }

  Future<void> _copy() async {
    final String? link = ShareLinks.forRoute(ref, widget.content.route);
    await Clipboard.setData(ClipboardData(text: link ?? widget.content.text));
    if (mounted) {
      Navigator.of(context).pop();
    }
    if (widget.hostContext.mounted) {
      showMessage(
        widget.hostContext,
        link == null ? 'Text copied' : 'Link copied',
      );
    }
  }

  Future<void> _shareOutside() async {
    final String text = _textWithLink;
    try {
      await SharePlus.instance.share(
        ShareParams(text: text, subject: widget.content.title),
      );
    } on Object {
      // Some desktop browsers have no share dialog.
      await Clipboard.setData(ClipboardData(text: text));
      if (widget.hostContext.mounted) {
        showMessage(
          widget.hostContext,
          'Sharing is not available here, so the text was copied instead',
        );
      }
    }
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final String me = ref.watch(communityRepositoryProvider).activeUserId;
    final List<ConversationEntity> chats =
        (ref.watch(conversationsProvider).value ?? const <ConversationEntity>[])
            .take(12)
            .toList();
    final CommunityPostEntity? post = widget.content.post;
    final bool hasLink =
        ShareLinks.forRoute(ref, widget.content.route) != null;

    return SheetBody(
      title: 'Share',
      children: <Widget>[
        Text('Send in a chat', style: text.titleSmall),
        const SizedBox(height: AppSpacing.xs),
        if (chats.isEmpty)
          Text(
            'People you message will show up here.',
            style: text.bodyMedium,
          )
        else
          SizedBox(
            height: 98,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: chats.length,
              separatorBuilder: (_, _) => const SizedBox(width: 4),
              itemBuilder: (_, int i) {
                final ConversationEntity chat = chats[i];
                final bool sent = _sentTo.contains(chat.id);
                final String name = chat.peerNameFor(me);
                return Semantics(
                  button: true,
                  label: sent ? 'Sent to $name' : 'Send to $name',
                  excludeSemantics: true,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: sent ? null : () => _sendTo(chat),
                    child: SizedBox(
                      width: 76,
                      child: Column(
                        children: <Widget>[
                          const SizedBox(height: 6),
                          Badge(
                            isLabelVisible: sent,
                            backgroundColor: Theme.of(
                              context,
                            ).colorScheme.primary,
                            label: const Icon(
                              Icons.check_rounded,
                              size: 12,
                              color: Colors.white,
                            ),
                            child: PersonAvatar(
                              userId: chat.peerIdFor(me),
                              name: name,
                              radius: 25,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            sent ? 'Sent' : name.split(' ').first,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        const Divider(height: AppSpacing.xl),
        if (post != null) ...<Widget>[
          _ShareRow(
            icon: Icons.repeat_rounded,
            label: 'Repost',
            onTap: () => _repost(post),
          ),
          _ShareRow(
            icon: Icons.format_quote_rounded,
            label: 'Quote with your thoughts',
            onTap: () {
              Navigator.of(context).pop();
              showPostComposer(widget.hostContext, quote: post);
            },
          ),
        ],
        _ShareRow(
          icon: hasLink ? Icons.link_rounded : Icons.copy_rounded,
          label: hasLink ? 'Copy link' : 'Copy text',
          onTap: _copy,
        ),
        _ShareRow(
          icon: Icons.ios_share_rounded,
          label: 'Share to another app',
          onTap: _shareOutside,
        ),
      ],
    );
  }
}

class _ShareRow extends StatelessWidget {
  const _ShareRow({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      minTileHeight: 48,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      ),
      leading: Icon(icon),
      title: Text(label, style: Theme.of(context).textTheme.titleSmall),
      onTap: onTap,
    );
  }
}
