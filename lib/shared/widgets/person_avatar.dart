import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_typography.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';
import 'package:unisphere/features/profile/presentation/providers/profile_providers.dart';
import 'package:unisphere/shared/models/social_models.dart';

/// Avatar photos by user id, from the campus directory and my own profile.
final Provider<Map<String, String>> avatarUrlsProvider =
    Provider<Map<String, String>>((Ref ref) {
      final String me = ref.watch(communityRepositoryProvider).activeUserId;
      final String? mine = ref
          .watch(currentStudentProfileProvider)
          .value
          ?.avatarUrl;
      return <String, String>{
        for (final CampusDirectoryMember m
            in ref.watch(campusDirectoryProvider).value ??
                const <CampusDirectoryMember>[])
          if (m.avatarUrl?.trim().isNotEmpty ?? false) m.userId: m.avatarUrl!,
        if (mine?.trim().isNotEmpty ?? false) me: mine!,
      };
    });

/// A person's photo, or their initials on a colour that is always theirs.
class PersonAvatar extends ConsumerWidget {
  const PersonAvatar({
    required this.userId,
    required this.name,
    this.radius = 20,
    super.key,
  });

  final String userId;
  final String name;
  final double radius;

  static String initialsOf(String name) {
    final List<String> words = name
        .replaceAll(RegExp(r'^(prof|dr|mr|mrs|ms)\.?\s+', caseSensitive: false), '')
        .trim()
        .split(RegExp(r'\s+'))
        .where((String w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) {
      return '?';
    }
    String first(String w) => String.fromCharCode(w.runes.first).toUpperCase();
    return words.length == 1
        ? first(words.first)
        : first(words.first) + first(words.last);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? url = ref.watch(
      avatarUrlsProvider.select((Map<String, String> m) => m[userId]),
    );
    return ExcludeSemantics(
      child: CircleAvatar(
        radius: radius,
        backgroundColor: AppColors.personColor(userId),
        foregroundImage: url == null ? null : NetworkImage(url),
        onForegroundImageError: url == null ? null : (_, _) {},
        child: Text(
          initialsOf(name),
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            fontFamily: AppTypography.displayFamily,
            fontSize: radius * 0.78,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}
