import 'package:flutter/material.dart';

import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';

enum UniSphereButtonVariant { primary, secondary, outlined, destructive }

/// Accessible, branded button supporting primary gradient, tonal, outlined,
/// and destructive styles with built-in loading state.
class UniSphereButton extends StatelessWidget {
  const UniSphereButton({
    required this.label,
    required this.onPressed,
    this.variant = UniSphereButtonVariant.primary,
    this.icon,
    this.isLoading = false,
    this.expand = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final UniSphereButtonVariant variant;
  final IconData? icon;
  final bool isLoading;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool enabled = onPressed != null && !isLoading;

    final Widget childContent = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        if (isLoading) ...<Widget>[
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: _foregroundColor(scheme),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
        ] else if (icon != null) ...<Widget>[
          Icon(icon, size: 18, color: _foregroundColor(scheme)),
          const SizedBox(width: AppSpacing.xs),
        ],
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: _foregroundColor(scheme),
            ),
          ),
        ),
      ],
    );

    final BorderRadius borderRadius = BorderRadius.circular(
      AppSpacing.radiusMd,
    );

    Widget button;
    if (variant == UniSphereButtonVariant.primary) {
      button = DecoratedBox(
        decoration: BoxDecoration(
          gradient: enabled ? AppColors.heroGradient : null,
          color: enabled ? null : scheme.surfaceContainerHighest,
          borderRadius: borderRadius,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: enabled ? onPressed : null,
            borderRadius: borderRadius,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.sm,
                ),
                child: childContent,
              ),
            ),
          ),
        ),
      );
    } else {
      button = Material(
        color: _backgroundColor(scheme, enabled),
        shape: RoundedRectangleBorder(
          borderRadius: borderRadius,
          side: variant == UniSphereButtonVariant.outlined
              ? BorderSide(color: scheme.outline)
              : BorderSide.none,
        ),
        child: InkWell(
          onTap: enabled ? onPressed : null,
          borderRadius: borderRadius,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.sm,
              ),
              child: childContent,
            ),
          ),
        ),
      );
    }

    if (expand) {
      return SizedBox(width: double.infinity, child: button);
    }
    return button;
  }

  Color _backgroundColor(ColorScheme scheme, bool enabled) {
    if (!enabled) {
      return scheme.surfaceContainerHighest;
    }
    return switch (variant) {
      UniSphereButtonVariant.primary => scheme.primary,
      UniSphereButtonVariant.secondary => scheme.primaryContainer,
      UniSphereButtonVariant.outlined => Colors.transparent,
      UniSphereButtonVariant.destructive => scheme.error,
    };
  }

  Color _foregroundColor(ColorScheme scheme) {
    if (onPressed == null && !isLoading) {
      return scheme.onSurfaceVariant;
    }
    return switch (variant) {
      UniSphereButtonVariant.primary => Colors.white,
      UniSphereButtonVariant.secondary => scheme.onPrimaryContainer,
      UniSphereButtonVariant.outlined => scheme.onSurface,
      UniSphereButtonVariant.destructive => scheme.onError,
    };
  }
}
