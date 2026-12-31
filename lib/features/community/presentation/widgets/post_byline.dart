import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/utils/date_time_formatter.dart';
import 'package:unisphere/features/social/data/sample_campus.dart';
import 'package:unisphere/shared/models/social_models.dart';
import 'package:unisphere/shared/widgets/person_avatar.dart';

/// Avatar, name, role and age of a post or comment. Opens the person's page.
class PostByline extends StatelessWidget {
  const PostByline({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.authorRole,
    required this.createdAt,
    this.detail,
    this.avatarRadius = 20,
    super.key,
  });

  /// Id of the content, so samples can say they are samples.
  final String id;
  final String authorId;
  final String authorName;
  final CampusRole authorRole;
  final DateTime createdAt;
  final String? detail;
  final double avatarRadius;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => context.push(AppRoutes.personPath(authorId)),
      child: Row(
        children: <Widget>[
          PersonAvatar(
            userId: authorId,
            name: authorName,
            radius: avatarRadius,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        authorName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                    if (authorRole.isTeacher) ...<Widget>[
                      const SizedBox(width: 4),
                      Icon(
                        Icons.verified_rounded,
                        size: 15,
                        color: theme.colorScheme.primary,
                        semanticLabel: 'Teacher',
                      ),
                    ],
                  ],
                ),
                Text(
                  <String>[
                    DateTimeFormatter.timeAgo(createdAt),
                    if (authorRole.isTeacher) 'Teacher',
                    ?detail,
                    if (SampleCampus.isSample(id)) 'Sample',
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
