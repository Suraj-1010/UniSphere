import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/utils/responsive_layout.dart';
import 'package:unisphere/core/utils/validators.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/core/widgets/unisphere_text_field.dart';
import 'package:unisphere/features/authentication/presentation/providers/auth_providers.dart';
import 'package:unisphere/features/authentication/presentation/widgets/auth_configuration_notice.dart';

/// Password recovery request screen sending a Supabase reset email link.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  String? _errorMessage;
  bool _emailSent = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submitResetRequest() async {
    setState(() => _errorMessage = null);
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    try {
      await ref
          .read(authControllerProvider.notifier)
          .sendPasswordResetEmail(_emailController.text);
      if (!mounted) {
        return;
      }
      setState(() => _emailSent = true);
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = AuthConfigurationNotice.formatError(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isBackendConfigured = ref
        .watch(authRepositoryProvider)
        .isBackendConfigured;
    final bool isLoading = ref.watch(authControllerProvider).isLoading;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Password Recovery')),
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
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: _emailSent
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            const Icon(
                              Icons.mark_email_read_outlined,
                              size: 48,
                              color: AppColors.success,
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              'Check Your Inbox',
                              textAlign: TextAlign.center,
                              style: textTheme.headlineSmall,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              'If an account exists for ${_emailController.text.trim()}, we sent a secure password reset link.',
                              textAlign: TextAlign.center,
                              style: textTheme.bodyMedium,
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            UniSphereButton(
                              label: 'Return to Sign In',
                              expand: true,
                              onPressed: () => context.pop(),
                            ),
                          ],
                        )
                      : Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Text(
                                'Reset your password',
                                style: textTheme.headlineSmall,
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                'Enter the email linked to your student account and we will send a recovery link.',
                                style: textTheme.bodyMedium,
                              ),
                              const SizedBox(height: AppSpacing.lg),
                              UniSphereTextField(
                                label: 'Email Address',
                                controller: _emailController,
                                hintText: 'student@university.edu',
                                prefixIcon: Icons.alternate_email_rounded,
                                keyboardType: TextInputType.emailAddress,
                                validator: Validators.email,
                              ),
                              const SizedBox(height: AppSpacing.lg),
                              UniSphereButton(
                                label: 'Send Recovery Link',
                                icon: Icons.send_rounded,
                                isLoading: isLoading,
                                expand: true,
                                onPressed: _submitResetRequest,
                              ),
                            ],
                          ),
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
