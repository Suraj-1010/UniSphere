import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:unisphere/app/frame/app_frame.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/utils/date_time_formatter.dart';
import 'package:unisphere/core/widgets/unisphere_empty_state.dart';
import 'package:unisphere/features/community/domain/entities/community_entities.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';
import 'package:unisphere/features/community/presentation/providers/feed_providers.dart';
import 'package:unisphere/features/community/presentation/widgets/community_side_column.dart';
import 'package:unisphere/features/social/domain/social_entities.dart';
import 'package:unisphere/features/social/presentation/providers/social_providers.dart';
import 'package:unisphere/features/social/presentation/screens/spaces_screen.dart';
import 'package:unisphere/features/study/domain/entities/study_entities.dart';
import 'package:unisphere/features/study/presentation/providers/study_providers.dart';
import 'package:unisphere/shared/models/social_models.dart';
import 'package:unisphere/shared/widgets/person_avatar.dart';

/// One search box for posts, people, spaces, events, bites and my notes.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({this.initialQuery = '', super.key});

  final String initialQuery;

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  late final TextEditingController _input = TextEditingController(
    text: widget.initialQuery,
  );

  @override
  void didUpdateWidget(SearchScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialQuery != widget.initialQuery) {
      _input.text = widget.initialQuery;
    }
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final String query = _input.text.trim().toLowerCase();
    return Scaffold(
      appBar: AppBar(
        leading: appBarFallbackLeading(context, AppRoutes.community),
        titleSpacing: 4,
        title: Padding(
          padding: const EdgeInsets.only(right: 12),
          child: TextField(
            controller: _input,
            autofocus: widget.initialQuery.isEmpty,
            textInputAction: TextInputAction.search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Search campus and your notes',
              isDense: true,
              suffixIcon: _input.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      onPressed: () => setState(_input.clear),
                      icon: const Icon(Icons.close_rounded, size: 20),
                    ),
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
              children: query.isEmpty
                  ? _suggestions(context)
                  : _results(context, query),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _suggestions(BuildContext context) {
    final List<MapEntry<String, int>> tags = ref.watch(trendingTagsProvider);
    if (tags.isEmpty) {
      return const <Widget>[
        UniSphereEmptyState(
          icon: Icons.search_rounded,
          title: 'Find anything on campus',
          description:
              'Posts, people, spaces, events, bites and your own notes.',
        ),
      ];
    }
    return <Widget>[
      const _SectionTitle('Trending this week'),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: <Widget>[
          for (final (int i, MapEntry<String, int> t) in tags.indexed)
            TagChip(tag: t.key, count: t.value, highlight: i == 0),
        ],
      ),
    ];
  }

  List<Widget> _results(BuildContext context, String query) {
    final bool isTag = query.startsWith('#');
    final String term = isTag ? query.substring(1) : query;
    bool has(Iterable<String?> fields) =>
        !isTag &&
        fields.any((String? f) => f != null && f.toLowerCase().contains(term));

    final TextTheme text = Theme.of(context).textTheme;
    final List<Widget> out = <Widget>[];
    void section(String title, Iterable<Widget> tiles) {
      final List<Widget> found = tiles.take(20).toList();
      if (found.isNotEmpty) {
        out
          ..add(_SectionTitle(title))
          ..addAll(found);
      }
    }

    Widget tile({
      required String title,
      required String subtitle,
      required Widget leading,
      required String route,
      bool tab = false,
    }) => ListTile(
      contentPadding: EdgeInsets.zero,
      leading: SizedBox(width: 40, child: Center(child: leading)),
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: text.titleSmall,
      ),
      subtitle: subtitle.isEmpty
          ? null
          : Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
      onTap: () => tab ? context.go(route) : context.push(route),
    );

    section('People', <Widget>[
      for (final CampusDirectoryMember m
          in ref.watch(campusDirectoryProvider).value ??
              const <CampusDirectoryMember>[])
        if (has(<String?>[m.displayName, m.department]))
          tile(
            title: m.displayName,
            subtitle: m.role.isTeacher ? 'Teacher' : m.department ?? 'Student',
            leading: PersonAvatar(
              userId: m.userId,
              name: m.displayName,
              radius: 18,
            ),
            route: AppRoutes.personPath(m.userId),
          ),
    ]);
    section('Posts', <Widget>[
      for (final CommunityPostEntity p
          in ref.watch(communityPostsProvider).value ??
              const <CommunityPostEntity>[])
        if (isTag
            ? p.tags.contains(term)
            : has(<String?>[p.title, p.body, p.authorName]))
          tile(
            title: p.headline,
            subtitle:
                '${p.authorName} · ${DateTimeFormatter.timeAgo(p.createdAt)}',
            leading: const Icon(Icons.article_outlined),
            route: AppRoutes.communityPostPath(p.id),
          ),
    ]);
    section('Spaces', <Widget>[
      for (final SpaceEntity s
          in ref.watch(spacesProvider).value ?? const <SpaceEntity>[])
        if (has(<String?>[s.name, s.description]))
          tile(
            title: s.name,
            subtitle: s.description,
            leading: SpaceBadge(s, size: 36),
            route: AppRoutes.spacePath(s.id),
          ),
    ]);
    section('Events', <Widget>[
      for (final CampusEventEntity e
          in ref.watch(eventsProvider).value ?? const <CampusEventEntity>[])
        if (has(<String?>[e.title, e.description, e.location]))
          tile(
            title: e.title,
            subtitle:
                '${DateTimeFormatter.formatShortDateTime(e.startsAt)} · ${e.location}',
            leading: Icon(e.category.icon),
            route: AppRoutes.eventPath(e.id),
          ),
    ]);
    section('Bites', <Widget>[
      for (final BiteEntity b
          in ref.watch(bitesProvider).value ?? const <BiteEntity>[])
        if (has(<String?>[b.subject, b.hook, b.reveal]))
          tile(
            title: b.hook,
            subtitle: b.subject,
            leading: const Icon(Icons.bolt_outlined),
            route: AppRoutes.bites,
          ),
    ]);
    section('Your notes', <Widget>[
      for (final StudyNoteEntity n
          in ref.watch(studyNotesProvider).value ?? const <StudyNoteEntity>[])
        if (has(<String?>[n.title, n.content, n.subjectName]))
          tile(
            title: n.title,
            subtitle: n.subjectName,
            leading: const Icon(Icons.sticky_note_2_outlined),
            route: AppRoutes.study,
            tab: true,
          ),
    ]);

    return out.isEmpty
        ? <Widget>[
            UniSphereEmptyState(
              icon: Icons.search_off_rounded,
              title: 'Nothing found for "${_input.text.trim()}"',
              description: 'Try a shorter word or check the spelling.',
            ),
          ]
        : out;
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 14, 0, 6),
    child: Text(title, style: Theme.of(context).textTheme.titleLarge),
  );
}
