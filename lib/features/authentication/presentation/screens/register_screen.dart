import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/utils/responsive_layout.dart';
import 'package:unisphere/core/utils/validators.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/core/widgets/unisphere_text_field.dart';
import 'package:unisphere/features/authentication/domain/entities/auth_user_entity.dart';
import 'package:unisphere/features/authentication/presentation/providers/auth_providers.dart';
import 'package:unisphere/features/authentication/presentation/widgets/auth_configuration_notice.dart';
import 'package:unisphere/features/profile/domain/entities/student_profile.dart';
import 'package:unisphere/features/profile/domain/entities/university_entity.dart';
import 'package:unisphere/features/profile/presentation/providers/profile_providers.dart';

/// Student registration screen capturing credentials and initial academic
/// details (university, department, and course/degree program).
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _universityController = TextEditingController();
  final TextEditingController _departmentController = TextEditingController();
  final TextEditingController _courseController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  String? _errorMessage;

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _universityController.dispose();
    _departmentController.dispose();
    _courseController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submitRegistration() async {
    setState(() => _errorMessage = null);
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    try {
      final AuthSignUpResult result = await ref
          .read(authControllerProvider.notifier)
          .register(
            email: _emailController.text,
            password: _passwordController.text,
            fullName: _fullNameController.text,
            universityName: _universityController.text,
            department: _departmentController.text,
            courseProgram: _courseController.text,
          );

      if (!mounted) {
        return;
      }

      if (result.requiresEmailConfirmation) {
        final String encodedEmail = Uri.encodeComponent(
          _emailController.text.trim(),
        );
        context.go('${AppRoutes.verifyEmail}?email=$encodedEmail');
      } else {
        final StudentProfile? profile = await ref.refresh(
          currentStudentProfileProvider.future,
        );
        if (mounted) {
          context.go(
            (profile != null && !profile.isOnboardingComplete)
                ? AppRoutes.profileSetup
                : AppRoutes.home,
          );
        }
      }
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
    final AsyncValue<List<UniversityEntity>> directoryAsync = ref.watch(
      universitiesSearchProvider(''),
    );
    final List<UniversityEntity> directory =
        directoryAsync.value ?? const <UniversityEntity>[];
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Create Student Account')),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: ListView(
              padding: ResponsiveLayout.horizontalPagePadding(context).add(
                const EdgeInsets.only(
                  top: AppSpacing.sm,
                  bottom: AppSpacing.xxl,
                ),
              ),
              children: <Widget>[
                Text(
                  'Join UniSphere',
                  style: textTheme.headlineSmall,
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  'Set up your private academic workspace and student profile.',
                  style: textTheme.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.md),
                AuthConfigurationNotice(
                  isBackendConfigured: isBackendConfigured,
                  errorMessage: _errorMessage,
                ),
                UniSphereCard(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        UniSphereTextField(
                          label: 'Full Name',
                          controller: _fullNameController,
                          hintText: 'Your full name',
                          prefixIcon: Icons.person_outline_rounded,
                          textInputAction: TextInputAction.next,
                          validator: (String? v) => Validators.requiredText(
                            v,
                            fieldName: 'Full name',
                            maxLength: 120,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        UniSphereTextField(
                          label: 'Email Address',
                          controller: _emailController,
                          hintText: 'student@university.edu',
                          prefixIcon: Icons.alternate_email_rounded,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          validator: Validators.email,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        UniSphereTextField(
                          label: 'University / Institution',
                          controller: _universityController,
                          hintText: 'Type your university name',
                          prefixIcon: Icons.account_balance_outlined,
                          textInputAction: TextInputAction.next,
                          validator: (String? v) => Validators.requiredText(
                            v,
                            fieldName: 'University',
                            maxLength: 200,
                          ),
                        ),
                        if (directory.isNotEmpty) ...<Widget>[
                          const SizedBox(height: AppSpacing.xs),
                          Wrap(
                            spacing: AppSpacing.xs,
                            runSpacing: AppSpacing.xxs,
                            children: directory.take(4).map((
                              UniversityEntity uni,
                            ) {
                              return ActionChip(
                                label: Text(
                                  uni.name,
                                  style: const TextStyle(fontSize: 12),
                                ),
                                onPressed: () {
                                  _universityController.text = uni.name;
                                },
                              );
                            }).toList(),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.md),
                        UniSphereTextField(
                          label: 'Department / Faculty',
                          controller: _departmentController,
                          hintText: 'e.g. School of Computing',
                          prefixIcon: Icons.domain_outlined,
                          textInputAction: TextInputAction.next,
                          validator: (String? v) => Validators.requiredText(
                            v,
                            fieldName: 'Department',
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        UniSphereTextField(
                          label: 'Course / Degree Program',
                          controller: _courseController,
                          hintText: 'e.g. B.Sc. Computer Science',
                          prefixIcon: Icons.school_outlined,
                          textInputAction: TextInputAction.next,
                          validator: (String? v) => Validators.requiredText(
                            v,
                            fieldName: 'Course / Program',
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        UniSphereTextField(
                          label: 'Password',
                          controller: _passwordController,
                          hintText: 'At least 8 characters with letters & numbers',
                          prefixIcon: Icons.lock_outline_rounded,
                          obscureText: true,
                          textInputAction: TextInputAction.next,
                          validator: Validators.strongPassword,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        UniSphereTextField(
                          label: 'Confirm Password',
                          controller: _confirmPasswordController,
                          hintText: 'Re-enter your password',
                          prefixIcon: Icons.verified_user_outlined,
                          obscureText: true,
                          textInputAction: TextInputAction.done,
                          validator: (String? v) => Validators.confirmPassword(
                            v,
                            _passwordController.text,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        UniSphereButton(
                          label: 'Create Student Account',
                          icon: Icons.person_add_alt_1_rounded,
                          isLoading: isLoading,
                          expand: true,
                          onPressed: _submitRegistration,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Text('Already have an account?', style: textTheme.bodyMedium),
                    TextButton(
                      onPressed: isLoading ? null : () => context.pop(),
                      child: const Text('Sign In'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
