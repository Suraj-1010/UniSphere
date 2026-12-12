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
import 'package:unisphere/features/profile/domain/entities/student_profile.dart';
import 'package:unisphere/features/profile/presentation/providers/profile_providers.dart';
import 'package:unisphere/features/profile/presentation/providers/user_preferences_provider.dart';
import 'package:unisphere/features/profile/presentation/widgets/student_avatar.dart';
import 'package:unisphere/shared/models/social_models.dart';
import 'package:unisphere/shared/widgets/status_badge.dart';

/// Primary Profile bottom-navigation tab displaying either the authenticated
/// campus member's live profile or sign-in / registration entry points.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final AuthSessionUser? authUser = ref.watch(currentAuthUserProvider);
    final AsyncValue<StudentProfile?> profileAsync = ref.watch(
      currentStudentProfileProvider,
    );
    final UserPreferencesState prefs = ref.watch(userPreferencesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Student Profile'),
        actions: <Widget>[
          if (authUser != null)
            IconButton(
              tooltip: 'Account & Security',
              onPressed: () => context.push(AppRoutes.accountSettings),
              icon: const Icon(Icons.manage_accounts_outlined),
            ),
          IconButton(
            tooltip: 'Settings',
            onPressed: () => context.push(AppRoutes.settings),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: ResponsiveLayout.maxContentWidth,
            ),
            child: ListView(
              padding: ResponsiveLayout.horizontalPagePadding(context).add(
                const EdgeInsets.only(
                  top: AppSpacing.sm,
                  bottom: AppSpacing.xxl,
                ),
              ),
              children: <Widget>[
                if (authUser == null)
                  _UnauthenticatedProfileCard(
                    textTheme: textTheme,
                    prefs: prefs,
                  )
                else
                  _AuthenticatedProfileCard(
                    authUser: authUser,
                    profile: profileAsync.value,
                    isLoading: profileAsync.isLoading,
                  ),
                const SizedBox(height: AppSpacing.lg),
                Text('Ecosystem Modules', style: textTheme.titleLarge),
                const SizedBox(height: AppSpacing.sm),
                UniSphereCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: <Widget>[
                      _ProfileMenuTile(
                        icon: Icons.forum_outlined,
                        title: 'Student & Teacher Chat',
                        subtitle:
                            'Direct campus messaging as ${prefs.campusRole.label}',
                        onTap: () => context.push(AppRoutes.messages),
                      ),
                      const Divider(),
                      _ProfileMenuTile(
                        icon: Icons.account_balance_wallet_outlined,
                        title: 'Student Wallet',
                        subtitle:
                            'Active currency: ${prefs.currencyCode} • Private expense tracking',
                        onTap: () => context.push(AppRoutes.wallet),
                      ),
                      const Divider(),
                      _ProfileMenuTile(
                        icon: Icons.handshake_outlined,
                        title: 'Skill Exchange',
                        subtitle: 'Teach skills you know & learn from peers',
                        onTap: () => context.push(AppRoutes.skillExchange),
                      ),
                      const Divider(),
                      _ProfileMenuTile(
                        icon: Icons.storefront_outlined,
                        title: 'Student Marketplace',
                        subtitle: 'Textbooks, electronics & campus supplies',
                        onTap: () => context.push(AppRoutes.marketplace),
                      ),
                      const Divider(),
                      _ProfileMenuTile(
                        icon: Icons.quiz_outlined,
                        title: 'Examination Center',
                        subtitle: 'Practice tests, timed exams & score history',
                        onTap: () => context.push(AppRoutes.examinations),
                      ),
                      const Divider(),
                      _ProfileMenuTile(
                        icon: Icons.auto_awesome_outlined,
                        title: 'AI Student Assistant',
                        subtitle: 'Context-aware study plans & explanations',
                        onTap: () => context.push(AppRoutes.aiAssistant),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text('Account & Preferences', style: textTheme.titleLarge),
                const SizedBox(height: AppSpacing.sm),
                UniSphereCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: <Widget>[
                      if (authUser != null) ...<Widget>[
                        _ProfileMenuTile(
                          icon: Icons.shield_outlined,
                          title: 'Account & Security',
                          subtitle:
                              'Password, email verification, logout & account deletion',
                          onTap: () => context.push(AppRoutes.accountSettings),
                        ),
                        const Divider(),
                      ],
                      _ProfileMenuTile(
                        icon: Icons.notifications_outlined,
                        title: 'Notifications',
                        subtitle: 'Class, assignment & community alerts',
                        onTap: () => context.push(AppRoutes.notifications),
                      ),
                      const Divider(),
                      _ProfileMenuTile(
                        icon: Icons.tune_rounded,
                        title: 'App Settings',
                        subtitle: 'Appearance, currency & study goal defaults',
                        onTap: () => context.push(AppRoutes.settings),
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

class _UnauthenticatedProfileCard extends StatelessWidget {
  const _UnauthenticatedProfileCard({
    required this.textTheme,
    required this.prefs,
  });

  final TextTheme textTheme;
  final UserPreferencesState prefs;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return UniSphereCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        children: <Widget>[
          CircleAvatar(
            radius: 38,
            backgroundColor: scheme.primaryContainer,
            child: Icon(
              prefs.campusRole.isTeacher
                  ? Icons.co_present_outlined
                  : Icons.person_outline_rounded,
              size: 38,
              color: scheme.primary,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xxs,
            alignment: WrapAlignment.center,
            children: <Widget>[
              const StatusBadge(
                label: 'Signed Out • Local Workspace',
                color: AppColors.primaryIndigo,
                icon: Icons.account_circle_outlined,
              ),
              StatusBadge(
                label: prefs.campusRole.label,
                color: prefs.campusRole.isTeacher
                    ? AppColors.success
                    : AppColors.primaryIndigo,
                icon: prefs.campusRole.isTeacher
                    ? Icons.co_present_outlined
                    : Icons.school_outlined,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Sign in to your Student Account',
            textAlign: TextAlign.center,
            style: textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            'Sync your profile photo, university, course program, academic schedule, and private study data securely.',
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            alignment: WrapAlignment.center,
            children: <Widget>[
              UniSphereButton(
                label: 'Sign In',
                icon: Icons.login_rounded,
                onPressed: () => context.push(AppRoutes.auth),
              ),
              UniSphereButton(
                label: 'Create Account',
                icon: Icons.person_add_alt_1_rounded,
                variant: UniSphereButtonVariant.secondary,
                onPressed: () => context.push(AppRoutes.register),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AuthenticatedProfileCard extends StatelessWidget {
  const _AuthenticatedProfileCard({
    required this.authUser,
    required this.profile,
    required this.isLoading,
  });

  final AuthSessionUser authUser;
  final StudentProfile? profile;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final CampusRole role = profile?.role ?? CampusRole.student;
    final String displayName =
        (profile?.fullName.trim().isNotEmpty ?? false)
            ? profile!.fullName
            : (authUser.fullNameMetadata ?? authUser.email);
    final String initials = profile?.initials ??
        (displayName.isNotEmpty ? displayName[0].toUpperCase() : 'S');
    final String? studentId = role.isStudent ? profile?.studentIdNumber : null;

    return UniSphereCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        children: <Widget>[
          StudentAvatar(
            initials: initials,
            avatarUrl: profile?.avatarUrl ?? authUser.avatarUrlMetadata,
            radius: 40,
            onEditTap: () => context.push(AppRoutes.profileEdit),
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xxs,
            alignment: WrapAlignment.center,
            children: <Widget>[
              StatusBadge(
                label: authUser.isEmailVerified
                    ? 'Verified ${role.label} Account'
                    : 'Email Verification Pending',
                color: authUser.isEmailVerified
                    ? AppColors.success
                    : AppColors.warning,
                icon: authUser.isEmailVerified
                    ? Icons.verified_outlined
                    : Icons.mark_email_unread_outlined,
              ),
              StatusBadge(
                label: role.label,
                color: role.isTeacher
                    ? AppColors.success
                    : AppColors.primaryIndigo,
                icon: role.isTeacher
                    ? Icons.co_present_outlined
                    : Icons.school_outlined,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            displayName,
            textAlign: TextAlign.center,
            style: textTheme.headlineSmall,
          ),
          const SizedBox(height: 2),
          Text(authUser.email, style: textTheme.bodySmall),
          if (role.isStudent &&
              studentId != null &&
              studentId.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.xxs),
            Text(
              'ID: ${studentId.trim()}',
              textAlign: TextAlign.center,
              style: textTheme.labelLarge,
            ),
          ],
          if (profile?.universityName != null) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Text(
              profile!.universityName!,
              textAlign: TextAlign.center,
              style: textTheme.titleSmall,
            ),
          ],
          if (role.isStudent && profile?.academicSummary != null) ...<Widget>[
            const SizedBox(height: 2),
            Text(
              profile!.academicSummary!,
              textAlign: TextAlign.center,
              style: textTheme.bodySmall,
            ),
          ],
          if (profile?.bio != null && profile!.bio!.trim().isNotEmpty) ...<
            Widget
          >[
            const SizedBox(height: AppSpacing.sm),
            Text(
              profile!.bio!,
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium,
            ),
          ],
          if (isLoading) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            const LinearProgressIndicator(),
          ],
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            alignment: WrapAlignment.center,
            children: <Widget>[
              UniSphereButton(
                label: (profile != null && !profile!.isOnboardingComplete)
                    ? 'Complete Profile Setup'
                    : 'Edit Profile',
                icon: Icons.edit_outlined,
                onPressed: () => context.push(
                  (profile != null && !profile!.isOnboardingComplete)
                      ? AppRoutes.profileSetup
                      : AppRoutes.profileEdit,
                ),
              ),
              UniSphereButton(
                label: 'Account Settings',
                icon: Icons.manage_accounts_outlined,
                variant: UniSphereButtonVariant.secondary,
                onPressed: () => context.push(AppRoutes.accountSettings),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProfileMenuTile extends StatelessWidget {
  const _ProfileMenuTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xxs,
      ),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: scheme.primaryContainer,
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        ),
        child: Icon(icon, color: scheme.primary, size: 20),
      ),
      title: Text(title, style: textTheme.titleSmall),
      subtitle: Text(subtitle, style: textTheme.bodySmall),
      trailing: Icon(
        Icons.chevron_right_rounded,
        color: scheme.onSurfaceVariant,
      ),
      onTap: onTap,
    );
  }
}
