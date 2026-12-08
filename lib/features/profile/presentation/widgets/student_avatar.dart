import 'package:flutter/material.dart';

import 'package:unisphere/app/theme/app_colors.dart';

/// Displays a student's profile photo with graceful fallback to initials and
/// an optional camera edit badge.
class StudentAvatar extends StatelessWidget {
  const StudentAvatar({
    required this.initials,
    this.avatarUrl,
    this.radius = 38,
    this.onEditTap,
    this.isUploading = false,
    super.key,
  });

  final String initials;
  final String? avatarUrl;
  final double radius;
  final VoidCallback? onEditTap;
  final bool isUploading;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool hasUrl = avatarUrl != null && avatarUrl!.trim().isNotEmpty;

    final Widget avatarCircle = Container(
      width: radius * 2,
      height: radius * 2,
      decoration: const BoxDecoration(
        gradient: AppColors.heroGradient,
        shape: BoxShape.circle,
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: hasUrl
          ? Image.network(
              avatarUrl!,
              width: radius * 2,
              height: radius * 2,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => _InitialsLabel(
                initials: initials,
                fontSize: radius * 0.68,
              ),
            )
          : _InitialsLabel(
              initials: initials,
              fontSize: radius * 0.68,
            ),
    );

    if (onEditTap == null && !isUploading) {
      return avatarCircle;
    }

    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        avatarCircle,
        if (isUploading)
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.45),
                shape: BoxShape.circle,
              ),
              child: const Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        if (onEditTap != null)
          Positioned(
            right: -2,
            bottom: -2,
            child: Material(
              color: scheme.primary,
              shape: CircleBorder(
                side: BorderSide(color: scheme.surface, width: 2),
              ),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: isUploading ? null : onEditTap,
                child: const Padding(
                  padding: EdgeInsets.all(7),
                  child: Icon(
                    Icons.photo_camera_outlined,
                    size: 16,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _InitialsLabel extends StatelessWidget {
  const _InitialsLabel({
    required this.initials,
    required this.fontSize,
  });

  final String initials;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Text(
      initials,
      style: TextStyle(
        color: Colors.white,
        fontSize: fontSize,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.5,
      ),
    );
  }
}
