import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/app/theme/app_typography.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/utils/date_time_formatter.dart';
import 'package:unisphere/core/utils/ui_feedback.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';
import 'package:unisphere/features/social/data/sample_campus.dart';
import 'package:unisphere/features/social/domain/social_entities.dart';
import 'package:unisphere/features/social/presentation/open_direct_chat.dart';
import 'package:unisphere/features/social/presentation/providers/social_providers.dart';
import 'package:unisphere/shared/models/social_models.dart';
import 'package:unisphere/shared/widgets/moderation_sheets.dart';
import 'package:unisphere/shared/widgets/person_avatar.dart';
import 'package:unisphere/shared/widgets/social_image.dart';

/// Full-screen stories. Tap right or left to move, hold to pause, reply to
/// send a direct message.
class StoryViewerScreen extends ConsumerWidget {
  const StoryViewerScreen({required this.authorId, super.key});

  final String authorId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Opened from a link or a refresh, the stories are not here yet.
    final AsyncValue<List<StoryEntity>> stories = ref.watch(storiesProvider);
    if (stories.isLoading && !stories.hasValue) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(child: CircularProgressIndicator(color: Colors.white)),
      );
    }
    return _StoryPlayer(authorId: authorId);
  }
}

class _StoryPlayer extends ConsumerStatefulWidget {
  const _StoryPlayer({required this.authorId});

  final String authorId;

  @override
  ConsumerState<_StoryPlayer> createState() => _StoryPlayerState();
}

class _StoryPlayerState extends ConsumerState<_StoryPlayer>
    with SingleTickerProviderStateMixin {
  static const Duration _perStory = Duration(seconds: 6);

  late final AnimationController _progress =
      AnimationController(vsync: this, duration: _perStory)
        ..addStatusListener((AnimationStatus s) {
          if (s == AnimationStatus.completed) {
            _move(1);
          }
        });
  final TextEditingController _reply = TextEditingController();
  final FocusNode _replyFocus = FocusNode();

  /// Fixed when the viewer opens, so watching does not reshuffle the order.
  late final List<StoryEntity> _queue;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    final List<StoryGroup> groups = ref.read(storyGroupsProvider);
    final int start = groups.indexWhere(
      (StoryGroup g) => g.authorId == widget.authorId,
    );
    // Someone's own story plays alone; others flow into the next person.
    final bool mine =
        widget.authorId == ref.read(communityRepositoryProvider).activeUserId;
    _queue = start < 0
        ? <StoryEntity>[]
        : <StoryEntity>[
            for (final StoryGroup g in groups.sublist(
              start,
              mine ? start + 1 : null,
            ))
              ...g.stories,
          ];
    final Set<String> seen = ref.read(seenStoriesProvider);
    final int firstUnseen = _queue.indexWhere(
      (StoryEntity s) => !seen.contains(s.id),
    );
    if (firstUnseen > 0 && _queue[firstUnseen].authorId == widget.authorId) {
      _index = firstUnseen;
    }
    _replyFocus.addListener(
      () => _replyFocus.hasFocus ? _progress.stop() : _resume(),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _show());
  }

  @override
  void dispose() {
    _progress.dispose();
    _reply.dispose();
    _replyFocus.dispose();
    super.dispose();
  }

  void _show() {
    if (!mounted || _queue.isEmpty) {
      return;
    }
    unawaited(
      ref.read(seenStoriesProvider.notifier).markSeen(_queue[_index].id),
    );
    _progress.value = 0;
    _resume();
  }

  void _resume() {
    // With reduced motion, stories wait for a tap instead of advancing.
    if (mounted && !MediaQuery.disableAnimationsOf(context)) {
      _progress.forward().ignore();
    }
  }

  void _close() =>
      context.canPop() ? context.pop() : context.go(AppRoutes.community);

  void _move(int by) {
    final int next = _index + by;
    if (next >= _queue.length) {
      _close();
      return;
    }
    setState(() => _index = next < 0 ? 0 : next);
    _show();
  }

  Future<void> _sendReply(String text) async {
    final String body = text.trim();
    if (body.isEmpty) {
      return;
    }
    final StoryEntity story = _queue[_index];
    final bool sent = await guardUi(context, () async {
      final ConversationEntity chat = await openDirectChatWith(
        ref,
        userId: story.authorId,
        name: story.authorName,
      );
      await ref
          .read(conversationsProvider.notifier)
          .sendMessage(
            conversationId: chat.id,
            body: story.body.isEmpty
                ? 'Replied to your story: $body'
                : 'Replied to your story “${story.body}”: $body',
          );
    }, success: 'Reply sent to ${story.authorName}');
    if (sent && mounted) {
      _reply.clear();
      _replyFocus.unfocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_queue.isEmpty) {
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Close',
            onPressed: _close,
            icon: const Icon(Icons.close_rounded),
          ),
        ),
        body: const Center(child: Text('This story has expired.')),
      );
    }
    final StoryEntity story = _queue[_index];
    final List<StoryEntity> sameAuthor = _queue
        .where((StoryEntity s) => s.authorId == story.authorId)
        .toList();
    final int position = sameAuthor.indexOf(story);
    final bool mine =
        story.authorId == ref.watch(communityRepositoryProvider).activeUserId;

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): _close,
        if (!_replyFocus.hasFocus) ...<ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.arrowRight): () => _move(1),
          const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _move(-1),
        },
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: Colors.black,
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  children: <Widget>[
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: AppColors.storyGradient(story.ink),
                          ),
                          child: Stack(
                            fit: StackFit.expand,
                            children: <Widget>[
                              if (story.imageUrl != null) ...<Widget>[
                                SocialImage(
                                  story.imageUrl!,
                                  fit: BoxFit.contain,
                                ),
                                if (story.body.isNotEmpty)
                                  const ColoredBox(color: Color(0x59000000)),
                              ],
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  28,
                                  90,
                                  28,
                                  40,
                                ),
                                child: Center(
                                  child: Text(
                                    story.body,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontFamily: AppTypography.displayFamily,
                                      fontSize: story.body.length > 120
                                          ? 22
                                          : 30,
                                      height: 1.25,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                              Row(
                                children: <Widget>[
                                  Expanded(
                                    child: _TapZone(
                                      label: 'Previous story',
                                      onTap: () => _move(-1),
                                      onHold: _progress.stop,
                                      onRelease: _resume,
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: _TapZone(
                                      label: 'Next story',
                                      onTap: () => _move(1),
                                      onHold: _progress.stop,
                                      onRelease: _resume,
                                    ),
                                  ),
                                ],
                              ),
                              Align(
                                alignment: Alignment.topCenter,
                                child: _header(story, sameAuthor, position, mine),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (!mine) _replyBar(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(
    StoryEntity story,
    List<StoryEntity> sameAuthor,
    int position,
    bool mine,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 4, 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Row(
              children: <Widget>[
                for (int i = 0; i < sameAuthor.length; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: AnimatedBuilder(
                        animation: _progress,
                        builder: (_, _) => LinearProgressIndicator(
                          minHeight: 3,
                          borderRadius: BorderRadius.circular(2),
                          backgroundColor: Colors.white.withValues(alpha: 0.35),
                          color: Colors.white,
                          value: i < position
                              ? 1
                              : i == position
                              ? _progress.value
                              : 0,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              PersonAvatar(
                userId: story.authorId,
                name: story.authorName,
                radius: 16,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  <String>[
                    if (mine) 'Your story' else story.authorName,
                    DateTimeFormatter.timeAgo(story.createdAt),
                    if (SampleCampus.isSample(story.id)) 'Sample',
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                tooltip: mine ? 'Delete story' : 'Report story',
                color: Colors.white,
                onPressed: () => mine ? _delete(story) : _report(story),
                icon: Icon(
                  mine ? Icons.delete_outline_rounded : Icons.flag_outlined,
                  size: 20,
                ),
              ),
              IconButton(
                tooltip: 'Close',
                color: Colors.white,
                onPressed: _close,
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _delete(StoryEntity story) async {
    _progress.stop();
    final bool deleted = await guardUi(
      context,
      () => ref.read(storiesProvider.notifier).remove(story.id),
      success: 'Story deleted',
    );
    if (deleted && mounted) {
      _close();
    }
  }

  Future<void> _report(StoryEntity story) async {
    _progress.stop();
    await ModerationSheets.showReportSheet(
      context,
      ref,
      targetType: ReportTargetType.story,
      targetId: story.id,
      targetLabel: 'Story by ${story.authorName}',
    );
    _resume();
  }

  Widget _replyBar() {
    return Theme(
      data: ThemeData.dark(useMaterial3: true),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Row(
          children: <Widget>[
            Expanded(
              child: TextField(
                controller: _reply,
                focusNode: _replyFocus,
                maxLength: 500,
                textInputAction: TextInputAction.send,
                onSubmitted: _sendReply,
                decoration: InputDecoration(
                  hintText: 'Reply privately',
                  counterText: '',
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
            ),
            for (final String emoji in const <String>['❤️', '😂', '👏'])
              IconButton(
                tooltip: 'Reply with $emoji',
                onPressed: () => _sendReply(emoji),
                icon: Text(emoji, style: const TextStyle(fontSize: 22)),
              ),
          ],
        ),
      ),
    );
  }
}

class _TapZone extends StatelessWidget {
  const _TapZone({
    required this.label,
    required this.onTap,
    required this.onHold,
    required this.onRelease,
  });

  final String label;
  final VoidCallback onTap;
  final VoidCallback onHold;
  final VoidCallback onRelease;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      onLongPressStart: (_) => onHold(),
      onLongPressEnd: (_) => onRelease(),
    ),
  );
}
