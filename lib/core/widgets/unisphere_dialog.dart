import 'package:flutter/material.dart';

import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';

/// Reusable confirmation and alert dialog following UniSphere's design system.
class UniSphereDialog extends StatelessWidget {
  const UniSphereDialog({
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.onConfirm,
    this.cancelLabel = 'Cancel',
    this.isDestructive = false,
    this.icon,
    super.key,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final String cancelLabel;
  final VoidCallback onConfirm;
  final bool isDestructive;
  final IconData? icon;

  static Future<bool?> show(
    BuildContext context, {
    required String title,
    required String message,
    required String confirmLabel,
    String cancelLabel = 'Cancel',
    bool isDestructive = false,
    IconData? icon,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return UniSphereDialog(
          title: title,
          message: message,
          confirmLabel: confirmLabel,
          cancelLabel: cancelLabel,
          isDestructive: isDestructive,
          icon: icon,
          onConfirm: () => Navigator.of(dialogContext).pop(true),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
      ),
      icon: icon != null
          ? Icon(
              icon,
              size: 32,
              color: isDestructive ? scheme.error : scheme.primary,
            )
          : null,
      title: Text(title, style: textTheme.titleLarge),
      content: Text(message, style: textTheme.bodyMedium),
      actionsPadding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(cancelLabel),
        ),
        UniSphereButton(
          label: confirmLabel,
          variant: isDestructive
              ? UniSphereButtonVariant.destructive
              : UniSphereButtonVariant.primary,
          onPressed: onConfirm,
        ),
      ],
    );
  }
}
