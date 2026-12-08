import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/utils/responsive_layout.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/core/widgets/unisphere_dialog.dart';
import 'package:unisphere/features/authentication/domain/entities/auth_user_entity.dart';
import 'package:unisphere/features/authentication/presentation/providers/auth_providers.dart';
import 'package:unisphere/features/authentication/presentation/widgets/auth_configuration_notice.dart';
import 'package:unisphere/shared/widgets/status_badge.dart';

/// Account security, email verification status, password management, logout,
/// and self-service permanent account deletion.
class AccountSettingsScreen extends ConsumerStatefulWidget {
  const AccountSettingsScreen({super.key});

  @override
  ConsumerState<AccountSettingsScreen> createState() =>
      _AccountSettingsScreenState();
}

class _AccountSettingsScreenState extends ConsumerState<AccountSettingsScreen> {
  String? _errorMessage;

  Future<void> _confirmSignOut() async {
    final bool? confirmed = await UniSphereDialog.show(
      context,
      title: 'Sign out of UniSphere?',
      message: 'You can sign back in anytime to access your synced workspace.',
      confirmLabel: 'Sign Out',
      icon: Icons.logout_rounded,
    );
    if (confirmed != true || !mounted) {
      return;
    }

    setState(() => _errorMessage = null);
    try {
      await ref.read(authControllerProvider.notifier).signOut();
      if (mounted) {
        context.go(AppRoutes.home);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = AuthConfigurationNotice.formatError(error);
        });
      }
    }
  }

  Future<void> _confirmAccountDeletion() async {
    final bool? confirmed = await UniSphereDialog.show(
      context,
      title: 'Delete student account permanently?',
      message:
          'This permanently deletes your authentication account, private student profile, uploaded avatar, and owned records. This action cannot be undone.',
      confirmLabel: 'Delete Permanently',
      isDestructive: true,
      icon: Icons.warning_amber_rounded,
    );
    if (confirmed != true || !mounted) {
      return;
    }

    setState(() => _errorMessage = null);
    try {
      await ref.read(authControllerProvider.notifier).deleteOwnAccount();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Your account has been deleted.')),
        );
        context.go(AppRoutes.home);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = AuthConfigurationNotice.formatError(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AuthSessionUser? user = ref.watch(currentAuthUserProvider);
    final bool isBusy = ref.watch(authControllerProvider).isLoading;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Account & Security')),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: ResponsiveLayout.horizontalPagePadding(context).add(
                const EdgeInsets.only(
                  top: AppSpacing.md,
                  bottom: AppSpacing.xxl,
                ),
              ),
              children: <Widget>[
                if (_errorMessage != null)
                  AuthConfigurationNotice(
                    isBackendConfigured: true,
                    errorMessage: _errorMessage,
                  ),
                UniSphereCard(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('Signed-In Email', style: textTheme.bodySmall),
                      const SizedBox(height: 2),
                      Text(
                        user?.email ?? 'Not signed in',
                        style: textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      if (user != null)
                        StatusBadge(
                          label: user.isEmailVerified
                              ? 'Email Verified'
                              : 'Email Verification Pending',
                          color: user.isEmailVerified
                              ? AppColors.success
                              : AppColors.warning,
                          icon: user.isEmailVerified
                              ? Icons.verified_outlined
                              : Icons.mark_email_unread_outlined,
                        ),
                      if (user != null && !user.isEmailVerified) ...<Widget>[
                        const SizedBox(height: AppSpacing.md),
                        UniSphereButton(
                          label: 'Verify Email Address',
                          variant: UniSphereButtonVariant.secondary,
                          onPressed: () {
                            final String encoded = Uri.encodeComponent(
                              user.email,
                            );
                            context.push(
                              '${AppRoutes.verifyEmail}?email=$encoded',
                            );
                          },
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text('Security & Preferences', style: textTheme.titleLarge),
                const SizedBox(height: AppSpacing.sm),
                UniSphereCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: <Widget>[
                      ListTile(
                        leading: const Icon(Icons.edit_outlined),
                        title: const Text('Edit Student Profile'),
                        subtitle: const Text(
                          'Update photo, university, department, and course',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => context.push(AppRoutes.profileEdit),
                      ),
                      const Divider(),
                      ListTile(
                        leading: const Icon(Icons.password_rounded),
                        title: const Text('Change Password'),
                        subtitle: const Text('Update your account password'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => context.push(AppRoutes.updatePassword),
                      ),
                      const Divider(),
                      ListTile(
                        leading: const Icon(Icons.tune_rounded),
                        title: const Text('App Preferences'),
                        subtitle: const Text(
                          'Theme mode, currency, and daily study target',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => context.push(AppRoutes.settings),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                UniSphereCard(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Icon(
                        Icons.privacy_tip_outlined,
                        color: scheme.primary,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'Your personal profile and financial records are protected by PostgreSQL Row Level Security (RLS) so only your authenticated session can read or modify private data.',
                          style: textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                UniSphereButton(
                  label: 'Sign Out Securely',
                  icon: Icons.logout_rounded,
                  variant: UniSphereButtonVariant.outlined,
                  isLoading: isBusy,
                  expand: true,
                  onPressed: user == null ? null : _confirmSignOut,
                ),
                const SizedBox(height: AppSpacing.xl),
                Text(
                  'Danger Zone',
                  style: textTheme.titleMedium?.copyWith(color: scheme.error),
                ),
                const SizedBox(height: AppSpacing.xs),
                UniSphereCard(
                  borderColor: scheme.error.withValues(alpha: 0.4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(
                        'Permanently delete your student account and all private data stored in UniSphere.',
                        style: textTheme.bodySmall,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      UniSphereButton(
                        label: 'Delete Account Permanently',
                        icon: Icons.delete_forever_outlined,
                        variant: UniSphereButtonVariant.destructive,
                        isLoading: isBusy,
                        expand: true,
                        onPressed: user == null ? null : _confirmAccountDeletion,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
