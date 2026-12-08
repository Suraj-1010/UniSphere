import 'package:flutter/material.dart';

import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/errors/app_exception.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';

/// Displays either a Supabase setup hint (when `.env.json` is not yet supplied)
/// or an inline error banner for authentication forms.
class AuthConfigurationNotice extends StatelessWidget {
  const AuthConfigurationNotice({
    required this.isBackendConfigured,
    this.errorMessage,
    super.key,
  });

  final bool isBackendConfigured;
  final String? errorMessage;

  static String formatError(Object error) {
    if (error is AppException) {
      return error.message;
    }
    return error.toString();
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (!isBackendConfigured) ...<Widget>[
          UniSphereCard(
            padding: const EdgeInsets.all(AppSpacing.md),
            borderColor: AppColors.info.withValues(alpha: 0.4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Icon(
                  Icons.integration_instructions_outlined,
                  color: AppColors.info,
                  size: 20,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Supabase credentials are not yet configured in .env.json. Form validation is active; see docs/SUPABASE_PHASE2_SETUP.md to connect cloud sign-in.',
                    style: textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (errorMessage != null && errorMessage!.trim().isNotEmpty) ...<Widget>[
          UniSphereCard(
            padding: const EdgeInsets.all(AppSpacing.md),
            backgroundColor: scheme.error.withValues(alpha: 0.08),
            borderColor: scheme.error.withValues(alpha: 0.4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(
                  Icons.error_outline_rounded,
                  color: scheme.error,
                  size: 20,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    errorMessage!,
                    style: textTheme.bodySmall?.copyWith(color: scheme.error),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
      ],
    );
  }
}
