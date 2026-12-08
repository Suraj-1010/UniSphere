import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/utils/responsive_layout.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/features/authentication/domain/entities/auth_user_entity.dart';
import 'package:unisphere/features/authentication/presentation/providers/auth_providers.dart';
import 'package:unisphere/features/authentication/presentation/widgets/auth_configuration_notice.dart';

/// Email verification confirmation and resend screen.
class EmailVerificationScreen extends ConsumerStatefulWidget {
  const EmailVerificationScreen({
    this.initialEmail,
    super.key,
  });

  final String? initialEmail;

  @override
  ConsumerState<EmailVerificationScreen> createState() =>
      _EmailVerificationScreenState();
}

class _EmailVerificationScreenState
    extends ConsumerState<EmailVerificationScreen> {
  String? _errorMessage;
  String? _statusMessage;
  bool _checkingStatus = false;

  String _resolvedEmail(AuthSessionUser? user) {
    if (widget.initialEmail != null && widget.initialEmail!.trim().isNotEmpty) {
      return widget.initialEmail!.trim();
    }
    return user?.email ?? '';
  }

  Future<void> _resendEmail(String email) async {
    if (email.isEmpty) {
      setState(() {
        _errorMessage = 'No email address available to resend verification.';
      });
      return;
    }
    setState(() {
      _errorMessage = null;
      _statusMessage = null;
    });
    try {
      await ref
          .read(authControllerProvider.notifier)
          .resendVerificationEmail(email);
      if (!mounted) {
        return;
      }
      setState(() {
        _statusMessage = 'Verification email resent to $email.';
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = AuthConfigurationNotice.formatError(error);
      });
    }
  }

  Future<void> _checkVerificationStatus() async {
    setState(() {
      _checkingStatus = true;
      _errorMessage = null;
      _statusMessage = null;
    });
    try {
      final AuthSessionUser? refreshed =
          await ref.read(authRepositoryProvider).refreshCurrentUser();
      if (!mounted) {
        return;
      }
      if (refreshed != null && refreshed.isEmailVerified) {
        context.go(AppRoutes.home);
      } else {
        setState(() {
          _statusMessage =
              'Email not yet confirmed. Open the link in your inbox, then sign in.';
        });
      }
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = AuthConfigurationNotice.formatError(error);
      });
    } finally {
      if (mounted) {
        setState(() => _checkingStatus = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AuthSessionUser? currentUser = ref.watch(currentAuthUserProvider);
    final bool isBackendConfigured = ref
        .watch(authRepositoryProvider)
        .isBackendConfigured;
    final bool isResending = ref.watch(authControllerProvider).isLoading;
    final String email = _resolvedEmail(currentUser);
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Verify Your Email')),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              padding: ResponsiveLayout.horizontalPagePadding(context).add(
                const EdgeInsets.only(
                  top: AppSpacing.md,
                  bottom: AppSpacing.xxl,
                ),
              ),
              children: <Widget>[
                AuthConfigurationNotice(
                  isBackendConfigured: isBackendConfigured,
                  errorMessage: _errorMessage,
                ),
                UniSphereCard(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      const Icon(
                        Icons.mark_email_unread_outlined,
                        size: 54,
                        color: AppColors.primaryIndigo,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'Verify your student email',
                        textAlign: TextAlign.center,
                        style: textTheme.headlineSmall,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        email.isNotEmpty
                            ? 'We sent a confirmation link to $email. Click the link to activate your UniSphere account.'
                            : 'Check your email inbox and click the confirmation link to activate your UniSphere account.',
                        textAlign: TextAlign.center,
                        style: textTheme.bodyMedium,
                      ),
                      if (_statusMessage != null) ...<Widget>[
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          _statusMessage!,
                          textAlign: TextAlign.center,
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.success,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.xl),
                      UniSphereButton(
                        label: "I've Verified My Email",
                        icon: Icons.verified_outlined,
                        isLoading: _checkingStatus,
                        expand: true,
                        onPressed: _checkVerificationStatus,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      UniSphereButton(
                        label: 'Resend Verification Email',
                        icon: Icons.refresh_rounded,
                        variant: UniSphereButtonVariant.secondary,
                        isLoading: isResending,
                        expand: true,
                        onPressed: () => _resendEmail(email),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      TextButton(
                        onPressed: () => context.go(AppRoutes.auth),
                        child: const Text('Back to Sign In'),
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
