import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/utils/validators.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/core/widgets/unisphere_text_field.dart';
import 'package:unisphere/features/community/domain/community_repository.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';
import 'package:unisphere/features/profile/domain/entities/student_profile.dart';
import 'package:unisphere/features/profile/presentation/providers/profile_providers.dart';
import 'package:unisphere/features/profile/presentation/providers/user_preferences_provider.dart';
import 'package:unisphere/shared/models/social_models.dart';

/// Modal bottom sheet allowing the user to edit/switch their own Student or
/// Teacher chat identity right inside the Chat screen.
class ChatIdentitySheet extends ConsumerStatefulWidget {
  const ChatIdentitySheet({super.key});

  @override
  ConsumerState<ChatIdentitySheet> createState() =>
      _ChatIdentitySheetState();
}

class _ChatIdentitySheetState
    extends ConsumerState<ChatIdentitySheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _studentIdController = TextEditingController();
  final TextEditingController _departmentController = TextEditingController();

  CampusRole _role = CampusRole.student;
  bool _hydrated = false;
  bool _saving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _studentIdController.dispose();
    _departmentController.dispose();
    super.dispose();
  }

  void _hydrateOnce(CommunityRepository repo) {
    if (_hydrated) {
      return;
    }
    _hydrated = true;
    _role = repo.activeUserRole;
    _nameController.text = repo.activeUserName;
    _studentIdController.text = repo.activeUserStudentId ?? '';
    _departmentController.text = repo.activeUserDepartment ?? '';
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false) || _saving) {
      return;
    }
    setState(() => _saving = true);
    try {
      final String cleanName = _nameController.text.trim();
      final String? cleanId = _role.isStudent
          ? _studentIdController.text.trim()
          : null;
      final String? cleanDept = _role.isStudent
          ? _departmentController.text.trim()
          : null;

      await ref.read(userPreferencesProvider.notifier).updateChatIdentity(
            role: _role,
            displayName: cleanName,
            studentIdNumber: cleanId,
            department: cleanDept,
          );

      final StudentProfile? existingProfile = ref
          .read(currentStudentProfileProvider)
          .value;
      if (existingProfile != null) {
        try {
          await ref
              .read(currentStudentProfileProvider.notifier)
              .saveProfile(
                existingProfile.copyWith(
                  fullName: cleanName,
                  role: _role,
                  studentIdNumber: cleanId,
                  clearStudentIdNumber: _role.isTeacher,
                  department: _role.isStudent
                      ? cleanDept
                      : existingProfile.department,
                ),
              );
        } catch (_) {
          // Offline / unconfigured backend fallback: local preferences already saved.
        }
      }

      if (mounted) {
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final CommunityRepository repo = ref.watch(communityRepositoryProvider);
    _hydrateOnce(repo);
    final TextTheme textTheme = Theme.of(context).textTheme;
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.xs,
          AppSpacing.lg,
          bottomInset + AppSpacing.lg,
        ),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text('My Chat Identity', style: textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                _role.isStudent
                    ? 'Students display Name, ID, Department, and Student role.'
                    : 'Teachers display Name and Teacher role.',
                style: textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.md),
              SegmentedButton<CampusRole>(
                segments: const <ButtonSegment<CampusRole>>[
                  ButtonSegment<CampusRole>(
                    value: CampusRole.student,
                    label: Text('Student'),
                    icon: Icon(Icons.school_outlined, size: 18),
                  ),
                  ButtonSegment<CampusRole>(
                    value: CampusRole.teacher,
                    label: Text('Teacher'),
                    icon: Icon(Icons.co_present_outlined, size: 18),
                  ),
                ],
                selected: <CampusRole>{_role},
                onSelectionChanged: (Set<CampusRole> selected) {
                  setState(() => _role = selected.first);
                },
              ),
              const SizedBox(height: AppSpacing.md),
              UniSphereTextField(
                label: _role.isTeacher ? 'Teacher Name' : 'Student Name',
                controller: _nameController,
                hintText: _role.isTeacher
                    ? 'e.g. Prof. Sarah Jenkins'
                    : 'e.g. Aarav Patel',
                prefixIcon: Icons.person_outline_rounded,
                validator: (String? v) => Validators.requiredText(
                  v,
                  fieldName: 'Name',
                  maxLength: 120,
                ),
              ),
              if (_role.isStudent) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                UniSphereTextField(
                  label: 'Student ID',
                  controller: _studentIdController,
                  hintText: 'e.g. STU-2041',
                  prefixIcon: Icons.badge_outlined,
                  validator: (String? v) => Validators.requiredText(
                    v,
                    fieldName: 'Student ID',
                    maxLength: 40,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                UniSphereTextField(
                  label: 'Department',
                  controller: _departmentController,
                  hintText: 'e.g. Computer Science',
                  prefixIcon: Icons.domain_outlined,
                  validator: (String? v) => Validators.requiredText(
                    v,
                    fieldName: 'Department',
                    maxLength: 150,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              UniSphereButton(
                label: 'Save Identity',
                icon: Icons.check_rounded,
                isLoading: _saving,
                expand: true,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
