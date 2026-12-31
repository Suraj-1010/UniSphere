import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/errors/app_exception.dart';
import 'package:unisphere/core/widgets/adaptive_sheet.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/features/community/domain/community_repository.dart';
import 'package:unisphere/features/community/domain/entities/community_entities.dart';
import 'package:unisphere/features/community/domain/feed_ranking.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';
import 'package:unisphere/features/community/presentation/widgets/quoted_post.dart';
import 'package:unisphere/shared/widgets/photo_picking.dart';
import 'package:unisphere/shared/widgets/social_image.dart';
import 'package:uuid/uuid.dart';

/// Opens the composer, optionally quoting another post.
Future<void> showPostComposer(
  BuildContext context, {
  CommunityPostEntity? quote,
  CommunityTopicCategory? category,
}) {
  return showAdaptiveSheet<void>(
    context,
    maxWidth: 600,
    builder: (_) => PostComposer(quote: quote, category: category),
  );
}

class PostComposer extends ConsumerStatefulWidget {
  const PostComposer({this.quote, this.category, super.key});

  final CommunityPostEntity? quote;
  final CommunityTopicCategory? category;

  @override
  ConsumerState<PostComposer> createState() => _PostComposerState();
}

class _PostComposerState extends ConsumerState<PostComposer> {
  static const int _maxPhotos = 4;
  static const int _maxOptions = 4;

  final TextEditingController _title = TextEditingController();
  final TextEditingController _body = TextEditingController();
  final List<TextEditingController> _options = <TextEditingController>[];
  final List<String> _photos = <String>[];

  late CommunityTopicCategory _category =
      widget.category ??
      widget.quote?.category ??
      CommunityTopicCategory.questions;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    for (final TextEditingController c in _options) {
      c.dispose();
    }
    super.dispose();
  }

  void _togglePoll() {
    setState(() {
      if (_options.isEmpty) {
        _options.addAll(<TextEditingController>[
          TextEditingController(),
          TextEditingController(),
        ]);
      } else {
        _options.clear();
      }
    });
  }

  Future<void> _addPhotos() async {
    setState(() => _busy = true);
    final List<String> urls = await pickAndStorePhotos(
      context,
      ref,
      max: _maxPhotos - _photos.length,
    );
    if (mounted) {
      setState(() {
        _photos.addAll(urls);
        _busy = false;
      });
    }
  }

  String? _problem(List<String> options) {
    final String text = '${_title.text}${_body.text}'.trim();
    if (text.length < 3 && _photos.isEmpty && widget.quote == null) {
      return 'Write a few words or add a photo first.';
    }
    if (_options.isNotEmpty && options.length < 2) {
      return 'A poll needs at least two different options.';
    }
    if (_options.isNotEmpty && text.length < 3) {
      return 'Add a question for your poll.';
    }
    return null;
  }

  Future<void> _publish() async {
    if (_busy) {
      return;
    }
    final List<String> options = _options
        .map((TextEditingController c) => c.text.trim())
        .where((String s) => s.isNotEmpty)
        .toSet()
        .toList();
    final String? problem = _problem(options);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final CommunityRepository me = ref.read(communityRepositoryProvider);
    try {
      await ref
          .read(communityPostsProvider.notifier)
          .createPost(
            CommunityPostEntity(
              id: const Uuid().v4(),
              authorId: me.activeUserId,
              authorName: me.activeUserName,
              authorRole: me.activeUserRole,
              category: _category,
              title: _title.text.trim(),
              body: _body.text.trim(),
              photoUrls: _photos,
              pollOptions: options,
              tags: FeedRanking.extractTags('${_title.text} ${_body.text}'),
              isRepost: widget.quote != null,
              repostOfId: widget.quote?.id,
              createdAt: DateTime.now(),
            ),
          );
      if (mounted) {
        Navigator.of(context).pop();
      }
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e is AppException
              ? e.message
              : 'Your post was not published. Check your connection and try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool isQuestion = _category == CommunityTopicCategory.questions;

    return SheetBody(
      title: widget.quote == null ? 'New post' : 'Quote post',
      children: <Widget>[
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: <Widget>[
            for (final CommunityTopicCategory c
                in CommunityTopicCategory.values)
              ChoiceChip(
                label: Text(c.shortLabel),
                selected: _category == c,
                onSelected: (_) => setState(() => _category = c),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        TextFormField(
          controller: _title,
          maxLength: 200,
          textCapitalization: TextCapitalization.sentences,
          style: theme.textTheme.titleLarge,
          decoration: _bare(
            isQuestion ? 'Your question in one line' : 'Title (optional)',
            theme.textTheme.titleLarge,
          ),
        ),
        TextFormField(
          controller: _body,
          minLines: 4,
          maxLines: 12,
          maxLength: 5000,
          textCapitalization: TextCapitalization.sentences,
          style: theme.textTheme.bodyLarge,
          decoration: _bare(
            isQuestion
                ? 'What have you tried so far? Add #tags to help people find it'
                : 'What do you want to share? Add #tags to help people find it',
            theme.textTheme.bodyLarge,
          ),
        ),
        if (_photos.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final String url in _photos)
                Stack(
                  children: <Widget>[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SocialImage(url, width: 96, height: 96),
                    ),
                    Positioned(
                      top: 2,
                      right: 2,
                      child: IconButton.filled(
                        style: IconButton.styleFrom(
                          foregroundColor: Theme.of(context).colorScheme.onPrimary,
                        ),
                        tooltip: 'Remove photo',
                        visualDensity: VisualDensity.compact,
                        iconSize: 14,
                        constraints: const BoxConstraints.tightFor(
                          width: 28,
                          height: 28,
                        ),
                        padding: EdgeInsets.zero,
                        onPressed: () => setState(() => _photos.remove(url)),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
        for (final (int i, TextEditingController c) in _options.indexed)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: TextFormField(
              controller: c,
              maxLength: 80,
              decoration: InputDecoration(
                hintText: 'Option ${i + 1}',
                counterText: '',
                suffixIcon: _options.length > 2
                    ? IconButton(
                        tooltip: 'Remove option',
                        onPressed: () => setState(() => _options.removeAt(i)),
                        icon: const Icon(Icons.close_rounded, size: 18),
                      )
                    : null,
              ),
            ),
          ),
        if (_options.isNotEmpty && _options.length < _maxOptions)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () =>
                  setState(() => _options.add(TextEditingController())),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add option'),
            ),
          ),
        if (widget.quote != null) ...<Widget>[
          const SizedBox(height: AppSpacing.xs),
          QuotedPost(widget.quote!.id, onTapEnabled: false),
        ],
        if (_error != null) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          Text(
            _error!,
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: <Widget>[
            IconButton(
              tooltip: 'Add photos',
              onPressed: _busy || _photos.length >= _maxPhotos
                  ? null
                  : _addPhotos,
              icon: const Icon(Icons.image_outlined),
            ),
            if (widget.quote == null)
              IconButton(
                tooltip: _options.isEmpty ? 'Add a poll' : 'Remove poll',
                isSelected: _options.isNotEmpty,
                onPressed: _togglePoll,
                icon: const Icon(Icons.poll_outlined),
              ),
            const Spacer(),
            UniSphereButton(
              label: 'Publish Post',
              isLoading: _busy,
              onPressed: _publish,
            ),
          ],
        ),
      ],
    );
  }

  InputDecoration _bare(String hint, TextStyle? style) {
    final ThemeData theme = Theme.of(context);
    return InputDecoration(
      hintText: hint,
      hintMaxLines: 3,
      hintStyle: style?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      counterText: '',
      filled: false,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(vertical: 8),
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
    );
  }
}
