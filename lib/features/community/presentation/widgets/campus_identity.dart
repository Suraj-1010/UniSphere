import 'package:flutter/material.dart';
import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/shared/models/social_models.dart';

/// Narrows the inbox or the directory to teachers or students.
enum InboxRoleFilter {
  all('All'),
  teachers('Teachers'),
  students('Students');

  const InboxRoleFilter(this.label);
  final String label;

  bool matches(CampusRole role) {
    return switch (this) {
      InboxRoleFilter.all => true,
      InboxRoleFilter.teachers => role.isTeacher,
      InboxRoleFilter.students => role.isStudent,
    };
  }
}

/// Compact pill badge explicitly labeling a user as `Student` or `Teacher`.
class CampusRoleBadge extends StatelessWidget {
  const CampusRoleBadge({
    required this.role,
    this.invertedOnPrimary = false,
    super.key,
  });

  final CampusRole role;
  final bool invertedOnPrimary;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color accent = role.isTeacher
        ? AppColors.success
        : AppColors.primaryIndigo;
    final Color bgColor = invertedOnPrimary
        ? scheme.onPrimary.withValues(alpha: 0.18)
        : accent.withValues(alpha: 0.14);
    final Color fgColor = invertedOnPrimary
        ? scheme.onPrimary
        : AppColors.readableAccent(accent, scheme.brightness);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: invertedOnPrimary
              ? scheme.onPrimary.withValues(alpha: 0.35)
              : accent.withValues(alpha: 0.32),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            role.isTeacher ? Icons.co_present_outlined : Icons.school_outlined,
            size: 12,
            color: fgColor,
          ),
          const SizedBox(width: 4),
          Text(
            role.label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: fgColor,
            ),
          ),
        ],
      ),
    );
  }
}

/// Strict role-aware identity block used everywhere in Campus Chat:
/// - **Student**: Name + `Student` badge + `ID: <id>` + `Dept: <department>`.
/// - **Teacher**: Name + `Teacher` badge ONLY (never Student ID or Department).
class CampusIdentityDisplay extends StatelessWidget {
  const CampusIdentityDisplay({
    required this.name,
    required this.role,
    this.studentId,
    this.department,
    this.nameStyle,
    this.metadataStyle,
    this.invertedOnPrimary = false,
    super.key,
  });

  final String name;
  final CampusRole role;
  final String? studentId;
  final String? department;
  final TextStyle? nameStyle;
  final TextStyle? metadataStyle;
  final bool invertedOnPrimary;

  static String resolveStudentId(String? raw) {
    if (raw != null && raw.trim().isNotEmpty) {
      return raw.trim();
    }
    return 'STU-1001';
  }

  static String resolveDepartment(String? raw) {
    if (raw != null && raw.trim().isNotEmpty) {
      return raw.trim();
    }
    return 'General Studies';
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextStyle effectiveNameStyle =
        nameStyle ??
        textTheme.titleSmall?.copyWith(
          color: invertedOnPrimary ? scheme.onPrimary : scheme.onSurface,
          fontWeight: FontWeight.w700,
        ) ??
        const TextStyle(fontWeight: FontWeight.w700);
    final TextStyle effectiveMetaStyle =
        metadataStyle ??
        textTheme.bodySmall?.copyWith(
          fontSize: 11.5,
          color: invertedOnPrimary
              ? scheme.onPrimary.withValues(alpha: 0.88)
              : scheme.onSurfaceVariant,
        ) ??
        const TextStyle(fontSize: 11.5);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Wrap(
          spacing: 6,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: effectiveNameStyle,
            ),
            CampusRoleBadge(
              role: role,
              invertedOnPrimary: invertedOnPrimary,
            ),
          ],
        ),
        if (role.isStudent) ...<Widget>[
          const SizedBox(height: 3),
          Wrap(
            spacing: 10,
            runSpacing: 2,
            children: <Widget>[
              Text(
                'ID: ${resolveStudentId(studentId)}',
                style: effectiveMetaStyle,
              ),
              Text(
                'Dept: ${resolveDepartment(department)}',
                style: effectiveMetaStyle,
              ),
            ],
          ),
        ],
      ],
    );
  }
}
