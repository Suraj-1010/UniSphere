import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/utils/date_time_formatter.dart';
import 'package:unisphere/core/utils/ui_feedback.dart';
import 'package:unisphere/core/widgets/adaptive_sheet.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';
import 'package:unisphere/features/community/presentation/widgets/campus_identity.dart';
import 'package:unisphere/features/community/presentation/widgets/photo_grid.dart';
import 'package:unisphere/features/community/presentation/widgets/quoted_post.dart';
import 'package:unisphere/shared/models/social_models.dart';
import 'package:unisphere/shared/widgets/moderation_sheets.dart';
import 'package:unisphere/shared/widgets/person_avatar.dart';
import 'package:unisphere/shared/widgets/photo_picking.dart';
import 'package:unisphere/shared/widgets/social_image.dart';

/// What a [ChatPanel] can do with messages. Direct chats and space channels
/// store them in different places.
abstract interface class ChatActions {
  Future<void> send(String body, {String? replyToId, String? imageUrl});
  Future<void> edit(String messageId, String body);
  Future<void> delete(String messageId);

  /// Null removes my reaction.
  Future<void> react(String messageId, String? emoji);
}

/// Message list and composer shared by direct chats (bubbles) and space
/// channels (a flat list with avatars).
class ChatPanel extends ConsumerStatefulWidget {
  const ChatPanel({
    required this.messages,
    required this.actions,
    required this.emptyText,
    required this.hintText,
    this.isGroup = false,
    this.isLoading = false,
    this.canModerate = false,
    this.lastSentStatus,
    super.key,
  });

  /// Oldest first.
  final List<ChatMessageEntity> messages;
  final ChatActions actions;
  final String emptyText;
  final String hintText;
  final bool isGroup;
  final bool isLoading;

  /// Whether I may delete other people's messages.
  final bool canModerate;

  /// Shown under my latest message, e.g. "Seen".
  final String? lastSentStatus;

  @override
  ConsumerState<ChatPanel> createState() => _ChatPanelState();
}

class _ChatPanelState extends ConsumerState<ChatPanel> {
  static const List<String> _emojis = <String>[
    '👍',
    '❤️',
    '😂',
    '😮',
    '😢',
    '🔥',
  ];

  final TextEditingController _input = TextEditingController();
  final FocusNode _focus = FocusNode();
  ChatMessageEntity? _replyTo;
  ChatMessageEntity? _editing;
  bool _busy = false;

  @override
  void dispose() {
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final String body = _input.text.trim();
    if (body.isEmpty || _busy) {
      return;
    }
    final ChatMessageEntity? editing = _editing;
    await _run(
      () => editing == null
          ? widget.actions.send(body, replyToId: _replyTo?.id)
          : widget.actions.edit(editing.id, body),
      clearInput: true,
    );
  }

  Future<void> _sendPhoto() async {
    setState(() => _busy = true);
    final List<String> urls = await pickAndStorePhotos(context, ref);
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    if (urls.isNotEmpty) {
      await _run(
        () => widget.actions.send(
          '',
          replyToId: _replyTo?.id,
          imageUrl: urls.first,
        ),
      );
    }
  }

  Future<void> _run(
    Future<void> Function() action, {
    bool clearInput = false,
  }) async {
    setState(() => _busy = true);
    final bool done = await guardUi(context, action);
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = false;
      if (done) {
        _replyTo = null;
        _editing = null;
        if (clearInput) {
          _input.clear();
        }
      }
    });
    _focus.requestFocus();
  }

  void _startReply(ChatMessageEntity m) {
    setState(() {
      _editing = null;
      _replyTo = m;
    });
    _focus.requestFocus();
  }

  void _cancelContext() {
    setState(() {
      if (_editing != null) {
        _input.clear();
      }
      _editing = null;
      _replyTo = null;
    });
  }

  void _react(ChatMessageEntity m, String emoji, String myId) => guardUi(
    context,
    () => widget.actions.react(m.id, m.reactions[myId] == emoji ? null : emoji),
  );

  Future<void> _showActions(ChatMessageEntity m, String myId) {
    final bool mine = m.senderId == myId;
    return showAdaptiveSheet<void>(
      context,
      maxWidth: 380,
      builder: (BuildContext sheet) {
        Widget row(IconData icon, String label, VoidCallback onTap) => ListTile(
          minTileHeight: 48,
          leading: Icon(icon),
          title: Text(label, style: Theme.of(sheet).textTheme.titleSmall),
          onTap: () {
            Navigator.of(sheet).pop();
            onTap();
          },
        );
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: <Widget>[
                    for (final String e in _emojis)
                      IconButton(
                        tooltip: 'React with $e',
                        style: IconButton.styleFrom(
                          backgroundColor: m.reactions[myId] == e
                              ? AppColors.marker
                              : null,
                        ),
                        onPressed: () {
                          Navigator.of(sheet).pop();
                          _react(m, e, myId);
                        },
                        icon: Text(e, style: const TextStyle(fontSize: 23)),
                      ),
                  ],
                ),
                const Divider(),
                row(Icons.reply_rounded, 'Reply', () => _startReply(m)),
                if (m.body.isNotEmpty)
                  row(Icons.copy_rounded, 'Copy text', () {
                    Clipboard.setData(ClipboardData(text: m.body));
                    showMessage(context, 'Text copied');
                  }),
                if (mine && m.body.isNotEmpty)
                  row(Icons.edit_outlined, 'Edit', () {
                    setState(() {
                      _replyTo = null;
                      _editing = m;
                      _input.text = m.body;
                    });
                    _focus.requestFocus();
                  }),
                if (mine || widget.canModerate)
                  row(
                    Icons.delete_outline_rounded,
                    'Delete for everyone',
                    () => guardUi(context, () => widget.actions.delete(m.id)),
                  ),
                if (!mine)
                  row(
                    Icons.flag_outlined,
                    'Report',
                    () => ModerationSheets.showReportSheet(
                      context,
                      ref,
                      targetType: ReportTargetType.message,
                      targetId: m.id,
                      targetLabel: m.preview,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String myId = ref.watch(communityRepositoryProvider).activeUserId;
    final List<ChatMessageEntity> messages = widget.messages;
    final Map<String, ChatMessageEntity> byId = <String, ChatMessageEntity>{
      for (final ChatMessageEntity m in messages) m.id: m,
    };
    final int lastMine = messages.lastIndexWhere(
      (ChatMessageEntity m) => m.senderId == myId,
    );

    return Column(
      children: <Widget>[
        Expanded(
          child: messages.isEmpty
              ? Center(
                  child: widget.isLoading
                      ? const CircularProgressIndicator()
                      : Padding(
                          padding: const EdgeInsets.all(AppSpacing.xl),
                          child: Text(
                            widget.emptyText,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                )
              : ListView.builder(
                  // Reversed so the newest message is always in view.
                  reverse: true,
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                  itemCount: messages.length,
                  itemBuilder: (_, int reversedIndex) {
                    final int i = messages.length - 1 - reversedIndex;
                    final ChatMessageEntity m = messages[i];
                    final ChatMessageEntity? previous = i == 0
                        ? null
                        : messages[i - 1];
                    final bool newDay =
                        previous == null ||
                        !_sameDay(previous.createdAt, m.createdAt);
                    // Groups also restart a run after a pause, to show the time.
                    final bool startsRun =
                        newDay ||
                        previous.senderId != m.senderId ||
                        (widget.isGroup &&
                            m.createdAt.difference(previous.createdAt) >
                                const Duration(minutes: 10));
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        if (newDay)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            child: Text(
                              DateTimeFormatter.dayLabel(m.createdAt),
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                        _MessageRow(
                          message: m,
                          repliedTo: byId[m.replyToId],
                          myId: myId,
                          isGroup: widget.isGroup,
                          startsRun: startsRun,
                          status: i == lastMine && !m.isDeleted
                              ? widget.lastSentStatus
                              : null,
                          onReply: () => _startReply(m),
                          onActions: () => _showActions(m, myId),
                          onReaction: (String e) => _react(m, e, myId),
                        ),
                      ],
                    );
                  },
                ),
        ),
        if (_replyTo != null || _editing != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 8, 0),
            child: Row(
              children: <Widget>[
                Icon(
                  _editing != null ? Icons.edit_outlined : Icons.reply_rounded,
                  size: 16,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _editing != null
                        ? 'Editing your message'
                        : '${_replyTo!.senderId == myId ? 'You' : _replyTo!.senderName}: ${_replyTo!.preview}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                IconButton(
                  tooltip: 'Cancel',
                  visualDensity: VisualDensity.compact,
                  onPressed: _cancelContext,
                  icon: const Icon(Icons.close_rounded, size: 18),
                ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 6, 12, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: IconButton(
                  tooltip: 'Send a photo',
                  onPressed: _busy || _editing != null ? null : _sendPhoto,
                  icon: const Icon(Icons.image_outlined),
                ),
              ),
              Expanded(
                child: TextField(
                  controller: _input,
                  focusNode: _focus,
                  minLines: 1,
                  maxLines: 5,
                  keyboardType: TextInputType.text,
                  textInputAction: TextInputAction.send,
                  textCapitalization: TextCapitalization.sentences,
                  onSubmitted: (_) => _submit(),
                  // Stay in the field after sending.
                  onEditingComplete: () {},
                  decoration: InputDecoration(hintText: widget.hintText),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: IconButton.filled(
                  style: IconButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.onPrimary,
                  ),
                  tooltip: _editing != null ? 'Save changes' : 'Send message',
                  onPressed: _busy ? null : _submit,
                  icon: Icon(
                    _editing != null
                        ? Icons.check_rounded
                        : Icons.arrow_upward_rounded,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MessageRow extends StatefulWidget {
  const _MessageRow({
    required this.message,
    required this.repliedTo,
    required this.myId,
    required this.isGroup,
    required this.startsRun,
    required this.status,
    required this.onReply,
    required this.onActions,
    required this.onReaction,
  });

  final ChatMessageEntity message;
  final ChatMessageEntity? repliedTo;
  final String myId;
  final bool isGroup;
  final bool startsRun;
  final String? status;
  final VoidCallback onReply;
  final VoidCallback onActions;
  final ValueChanged<String> onReaction;

  @override
  State<_MessageRow> createState() => _MessageRowState();
}

class _MessageRowState extends State<_MessageRow> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final ChatMessageEntity m = widget.message;
    final Widget content = widget.isGroup ? _group(context) : _bubble(context);
    if (m.isDeleted) {
      return content;
    }
    return MouseRegion(
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: Dismissible(
        key: ValueKey<String>('swipe-${m.id}'),
        // Swipe right to reply; the message itself never leaves.
        direction: DismissDirection.startToEnd,
        dismissThresholds: const <DismissDirection, double>{
          DismissDirection.startToEnd: 0.18,
        },
        confirmDismiss: (_) async {
          widget.onReply();
          return false;
        },
        background: const Align(
          alignment: Alignment.centerLeft,
          child: Icon(Icons.reply_rounded, size: 20),
        ),
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onLongPress: widget.onActions,
          onSecondaryTap: widget.onActions,
          child: content,
        ),
      ),
    );
  }

  /// Pointer users get a visible way in; touch users press and hold.
  Widget _moreButton() => Visibility.maintain(
    visible: _hovering,
    child: IconButton(
      tooltip: 'Message options',
      visualDensity: VisualDensity.compact,
      iconSize: 18,
      onPressed: widget.onActions,
      icon: const Icon(Icons.more_horiz_rounded),
    ),
  );

  Widget _bubble(BuildContext context) {
    final ChatMessageEntity m = widget.message;
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool mine = m.senderId == widget.myId;
    final Color ink = mine ? scheme.onPrimary : scheme.onSurface;
    const Radius big = Radius.circular(18);
    const Radius small = Radius.circular(6);

    return Padding(
      padding: EdgeInsets.only(top: widget.startsRun ? 12 : 3),
      child: Column(
        crossAxisAlignment: mine
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: <Widget>[
          if (widget.startsRun)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 5),
              child: CampusIdentityDisplay(
                name: m.senderName,
                role: m.senderRole,
                studentId: m.senderStudentId,
                department: m.senderDepartment,
                nameStyle: theme.textTheme.labelLarge,
              ),
            ),
          LayoutBuilder(
            builder: (_, BoxConstraints box) => Row(
              mainAxisAlignment: mine
                  ? MainAxisAlignment.end
                  : MainAxisAlignment.start,
              children: <Widget>[
                if (mine && !m.isDeleted && box.maxWidth > 420) _moreButton(),
                Flexible(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: (box.maxWidth * 0.82).clamp(0, 440),
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: m.isDeleted
                            ? Colors.transparent
                            : mine
                            ? scheme.primary
                            : scheme.surfaceContainerHighest,
                        border: m.isDeleted
                            ? Border.all(color: scheme.outline)
                            : null,
                        borderRadius: BorderRadius.only(
                          topLeft: mine || widget.startsRun ? big : small,
                          topRight: !mine || widget.startsRun ? big : small,
                          bottomLeft: mine ? big : small,
                          bottomRight: mine ? small : big,
                        ),
                      ),
                      child: _MessageContent(
                        message: m,
                        repliedTo: widget.repliedTo,
                        myId: widget.myId,
                        ink: ink,
                      ),
                    ),
                  ),
                ),
                if (!mine && !m.isDeleted && box.maxWidth > 420) _moreButton(),
              ],
            ),
          ),
          _Reactions(m, myId: widget.myId, onTap: widget.onReaction),
          if (widget.status != null)
            Padding(
              padding: const EdgeInsets.only(top: 3, right: 4),
              child: Text(widget.status!, style: theme.textTheme.bodySmall),
            ),
        ],
      ),
    );
  }

  Widget _group(BuildContext context) {
    final ChatMessageEntity m = widget.message;
    final ThemeData theme = Theme.of(context);
    return Container(
      padding: EdgeInsets.fromLTRB(4, widget.startsRun ? 12 : 2, 4, 2),
      color: _hovering
          ? theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5)
          : Colors.transparent,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 48,
            child: widget.startsRun
                ? Align(
                    alignment: Alignment.topLeft,
                    child: PersonAvatar(
                      userId: m.senderId,
                      name: m.senderName,
                      radius: 18,
                    ),
                  )
                : null,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (widget.startsRun)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Wrap(
                      spacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Text(m.senderName, style: theme.textTheme.titleSmall),
                        if (m.senderRole.isTeacher)
                          CampusRoleBadge(role: m.senderRole),
                        Text(
                          DateTimeFormatter.formatTime(m.createdAt),
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                _MessageContent(
                  message: m,
                  repliedTo: widget.repliedTo,
                  myId: widget.myId,
                  ink: theme.colorScheme.onSurface,
                  showTime: false,
                ),
                _Reactions(m, myId: widget.myId, onTap: widget.onReaction),
              ],
            ),
          ),
          if (!m.isDeleted) _moreButton(),
        ],
      ),
    );
  }
}

/// Everything inside a message: what it answers, photo, shared post, text.
class _MessageContent extends StatelessWidget {
  const _MessageContent({
    required this.message,
    required this.repliedTo,
    required this.myId,
    required this.ink,
    this.showTime = true,
  });

  final ChatMessageEntity message;
  final ChatMessageEntity? repliedTo;
  final String myId;
  final Color ink;
  final bool showTime;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final ChatMessageEntity m = message;
    final TextStyle? meta = text.bodySmall?.copyWith(
      fontSize: 11,
      color: ink.withValues(alpha: 0.72),
    );
    if (m.isDeleted) {
      return Text('Message deleted', style: text.bodyMedium);
    }
    final String footer = <String>[
      if (m.isEdited) 'edited',
      if (showTime) DateTimeFormatter.formatTime(m.createdAt),
    ].join(' · ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (repliedTo != null)
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.only(left: 8),
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(width: 2, color: ink.withValues(alpha: 0.5)),
              ),
            ),
            child: Text(
              '${repliedTo!.senderId == myId ? 'You' : repliedTo!.senderName}: ${repliedTo!.preview}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: meta?.copyWith(fontSize: 12),
            ),
          ),
        if (m.imageUrl != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Semantics(
              button: true,
              label: 'Open photo',
              child: GestureDetector(
                onTap: () => showPhotoViewer(context, <String>[m.imageUrl!]),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxHeight: 280,
                      maxWidth: 320,
                    ),
                    child: SocialImage(m.imageUrl!),
                  ),
                ),
              ),
            ),
          ),
        if (m.sharedPostId != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: QuotedPost(m.sharedPostId),
          ),
        if (m.body.isNotEmpty)
          Text(
            m.body,
            style: text.bodyLarge?.copyWith(fontSize: 15, color: ink),
          ),
        if (footer.isNotEmpty) Text(footer, style: meta),
      ],
    );
  }
}

class _Reactions extends StatelessWidget {
  const _Reactions(this.message, {required this.myId, required this.onTap});

  final ChatMessageEntity message;
  final String myId;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    if (message.reactions.isEmpty) {
      return const SizedBox.shrink();
    }
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Map<String, int> counts = <String, int>{};
    for (final String e in message.reactions.values) {
      counts[e] = (counts[e] ?? 0) + 1;
    }
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Wrap(
        spacing: 4,
        children: <Widget>[
          for (final MapEntry<String, int> e in counts.entries)
            Semantics(
              button: true,
              label: '${e.value} reacted with ${e.key}',
              excludeSemantics: true,
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () => onTap(e.key),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: message.reactions[myId] == e.key
                        ? scheme.primaryContainer
                        : scheme.surface,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: message.reactions[myId] == e.key
                          ? scheme.primary
                          : scheme.outline,
                    ),
                  ),
                  child: Text(
                    e.value > 1 ? '${e.key} ${e.value}' : e.key,
                    style: TextStyle(fontSize: 12, color: scheme.onSurface),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
