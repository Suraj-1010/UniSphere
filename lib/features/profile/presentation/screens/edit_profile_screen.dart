import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/utils/responsive_layout.dart';
import 'package:unisphere/core/utils/validators.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/core/widgets/unisphere_loading_indicator.dart';
import 'package:unisphere/core/widgets/unisphere_text_field.dart';
import 'package:unisphere/features/authentication/presentation/widgets/auth_configuration_notice.dart';
import 'package:unisphere/features/profile/domain/entities/student_profile.dart';
import 'package:unisphere/features/profile/domain/entities/university_entity.dart';
import 'package:unisphere/features/profile/presentation/providers/profile_providers.dart';
import 'package:unisphere/features/profile/presentation/providers/user_preferences_provider.dart';
import 'package:unisphere/features/profile/presentation/widgets/student_avatar.dart';
import 'package:unisphere/shared/models/currency_option.dart';
import 'package:unisphere/shared/models/social_models.dart';

/// Handles both initial Profile Creation (`/profile/setup`) and subsequent
/// Profile Editing (`/profile/edit`), supporting Student & Teacher campus roles.
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({
    this.isInitialSetup = false,
    super.key,
  });

  final bool isInitialSetup;

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _universityController = TextEditingController();
  final TextEditingController _departmentController = TextEditingController();
  final TextEditingController _courseController = TextEditingController();
  final TextEditingController _studentIdController = TextEditingController();
  final TextEditingController _bioController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();

  CampusRole _selectedRole = CampusRole.student;
  int? _selectedYear;
  String _selectedCurrency = 'USD';
  bool _hydratedFromProfile = false;
  bool _isSaving = false;
  bool _isUploadingPhoto = false;
  String? _errorMessage;

  @override
  void dispose() {
    _fullNameController.dispose();
    _universityController.dispose();
    _departmentController.dispose();
    _courseController.dispose();
    _studentIdController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  void _hydrateOnce(StudentProfile profile) {
    if (_hydratedFromProfile) {
      return;
    }
    _hydratedFromProfile = true;
    _selectedRole = profile.role;
    _fullNameController.text = profile.fullName;
    _universityController.text = profile.universityName ?? '';
    _departmentController.text = profile.department ?? '';
    _courseController.text = profile.courseProgram ?? '';
    _studentIdController.text = profile.studentIdNumber ?? '';
    _bioController.text = profile.bio ?? '';
    _selectedYear = profile.academicYear;
    _selectedCurrency = profile.preferredCurrency;
  }

  Future<void> _pickAndUploadAvatar() async {
    final ImageSource? source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Choose from Photo Library'),
                onTap: () =>
                    Navigator.of(sheetContext).pop(ImageSource.gallery),
              ),
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('Take a New Photo'),
                onTap: () => Navigator.of(sheetContext).pop(ImageSource.camera),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
          ),
        );
      },
    );

    if (source == null) {
      return;
    }

    setState(() {
      _errorMessage = null;
      _isUploadingPhoto = true;
    });

    try {
      final XFile? picked = await _imagePicker.pickImage(
        source: source,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );
      if (picked == null) {
        return;
      }

      final Uint8List bytes = await picked.readAsBytes();
      final ({String extension, String mimeType}) mediaInfo = _resolveMediaInfo(
        picked,
      );

      await ref
          .read(currentStudentProfileProvider.notifier)
          .uploadAvatarAndSave(
            bytes: bytes,
            fileExtension: mediaInfo.extension,
            mimeType: mediaInfo.mimeType,
          );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile photo updated.')),
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = AuthConfigurationNotice.formatError(error);
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isUploadingPhoto = false);
      }
    }
  }

  ({String extension, String mimeType}) _resolveMediaInfo(XFile file) {
    final String lowerName = file.name.toLowerCase();
    final String? explicitMime = file.mimeType?.toLowerCase();
    if (explicitMime == 'image/png' || lowerName.endsWith('.png')) {
      return (extension: 'png', mimeType: 'image/png');
    }
    if (explicitMime == 'image/webp' || lowerName.endsWith('.webp')) {
      return (extension: 'webp', mimeType: 'image/webp');
    }
    return (extension: 'jpg', mimeType: 'image/jpeg');
  }

  Future<void> _saveProfile(StudentProfile current) async {
    setState(() => _errorMessage = null);
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    setState(() => _isSaving = true);
    try {
      final String trimmedStudentId = _studentIdController.text.trim();
      final StudentProfile updated = current.copyWith(
        fullName: _fullNameController.text.trim(),
        role: _selectedRole,
        studentIdNumber: _selectedRole.isStudent && trimmedStudentId.isNotEmpty
            ? trimmedStudentId
            : null,
        clearStudentIdNumber:
            _selectedRole.isTeacher || trimmedStudentId.isEmpty,
        universityName: _universityController.text.trim(),
        department: _departmentController.text.trim(),
        courseProgram: _courseController.text.trim(),
        bio: _bioController.text.trim(),
        academicYear: _selectedRole.isStudent ? _selectedYear : null,
        clearAcademicYear: _selectedRole.isTeacher || _selectedYear == null,
        preferredCurrency: _selectedCurrency,
        isOnboardingComplete: true,
      );

      await ref
          .read(currentStudentProfileProvider.notifier)
          .saveProfile(updated);

      await ref.read(userPreferencesProvider.notifier).updateChatIdentity(
            role: updated.role,
            displayName: updated.fullName,
            studentIdNumber: updated.studentIdNumber,
            department: updated.department,
          );

      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${updated.role.label} profile saved.'),
        ),
      );
      if (widget.isInitialSetup || !context.canPop()) {
        context.go(AppRoutes.home);
      } else {
        context.pop();
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = AuthConfigurationNotice.formatError(error);
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<StudentProfile?> profileAsync = ref.watch(
      currentStudentProfileProvider,
    );
    final AsyncValue<List<UniversityEntity>> directoryAsync = ref.watch(
      universitiesSearchProvider(''),
    );
    final List<UniversityEntity> directory =
        directoryAsync.value ?? const <UniversityEntity>[];
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.isInitialSetup
              ? 'Complete Campus Profile'
              : 'Edit Student Profile',
        ),
      ),
      body: SafeArea(
        child: profileAsync.when(
          loading: () => const UniSphereLoadingIndicator(
            message: 'Loading your profile...',
          ),
          error: (Object error, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Text(AuthConfigurationNotice.formatError(error)),
            ),
          ),
          data: (StudentProfile? profile) {
            if (profile == null) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        'Sign in required to edit your student profile.',
                        style: textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      UniSphereButton(
                        label: 'Go to Sign In',
                        onPressed: () => context.go(AppRoutes.auth),
                      ),
                    ],
                  ),
                ),
              );
            }

            _hydrateOnce(profile);

            return Align(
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
                    Center(
                      child: Column(
                        children: <Widget>[
                          StudentAvatar(
                            initials: profile.initials,
                            avatarUrl: profile.avatarUrl,
                            radius: 44,
                            isUploading: _isUploadingPhoto,
                            onEditTap: _pickAndUploadAvatar,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          TextButton.icon(
                            onPressed: _isUploadingPhoto
                                ? null
                                : _pickAndUploadAvatar,
                            icon: const Icon(
                              Icons.file_upload_outlined,
                              size: 18,
                            ),
                            label: const Text('Upload Profile Photo'),
                          ),
                        ],
                      ),
                    ),
                    if (_errorMessage != null) ...<Widget>[
                      const SizedBox(height: AppSpacing.sm),
                      AuthConfigurationNotice(
                        isBackendConfigured: true,
                        errorMessage: _errorMessage,
                      ),
                    ],
                    const SizedBox(height: AppSpacing.sm),
                    UniSphereCard(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Text('Campus Role', style: textTheme.titleSmall),
                            const SizedBox(height: AppSpacing.xs),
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
                                  icon: Icon(
                                    Icons.co_present_outlined,
                                    size: 18,
                                  ),
                                ),
                              ],
                              selected: <CampusRole>{_selectedRole},
                              onSelectionChanged: (Set<CampusRole> selected) {
                                setState(() => _selectedRole = selected.first);
                              },
                            ),
                            const SizedBox(height: AppSpacing.md),
                            UniSphereTextField(
                              label: 'Full Name',
                              controller: _fullNameController,
                              prefixIcon: Icons.person_outline_rounded,
                              validator: (String? v) => Validators.requiredText(
                                v,
                                fieldName: 'Full name',
                                maxLength: 120,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            UniSphereTextField(
                              label: 'University / Institution',
                              controller: _universityController,
                              prefixIcon: Icons.account_balance_outlined,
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
                              prefixIcon: Icons.domain_outlined,
                              validator: (String? v) => _selectedRole.isStudent
                                  ? Validators.requiredText(
                                      v,
                                      fieldName: 'Department',
                                    )
                                  : Validators.optionalMaxLength(
                                      v,
                                      fieldName: 'Department',
                                      maxLength: 150,
                                    ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            UniSphereTextField(
                              label: _selectedRole.isTeacher
                                  ? 'Subject / Teaching Specialty (Optional)'
                                  : 'Course / Degree Program',
                              controller: _courseController,
                              prefixIcon: Icons.school_outlined,
                              validator: (String? v) => _selectedRole.isStudent
                                  ? Validators.requiredText(
                                      v,
                                      fieldName: 'Course / Program',
                                    )
                                  : Validators.optionalMaxLength(
                                      v,
                                      fieldName: 'Subject',
                                      maxLength: 150,
                                    ),
                            ),
                            if (_selectedRole.isStudent) ...<Widget>[
                              const SizedBox(height: AppSpacing.md),
                              UniSphereTextField(
                                label: 'Student ID',
                                controller: _studentIdController,
                                hintText: 'e.g. STU-2041',
                                prefixIcon: Icons.badge_outlined,
                                validator: (String? v) => widget.isInitialSetup
                                    ? Validators.requiredText(
                                        v,
                                        fieldName: 'Student ID',
                                        maxLength: 40,
                                      )
                                    : Validators.optionalMaxLength(
                                        v,
                                        fieldName: 'Student ID',
                                        maxLength: 40,
                                      ),
                              ),
                              const SizedBox(height: AppSpacing.md),
                              Text(
                                'Academic Year',
                                style: textTheme.titleSmall,
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              DropdownButtonFormField<int?>(
                                isExpanded: true,
                                initialValue: _selectedYear,
                                items: <DropdownMenuItem<int?>>[
                                  const DropdownMenuItem<int?>(
                                    value: null,
                                    child: Text('Not specified'),
                                  ),
                                  ...List<DropdownMenuItem<int?>>.generate(8, (
                                    int index,
                                  ) {
                                    final int year = index + 1;
                                    return DropdownMenuItem<int?>(
                                      value: year,
                                      child: Text('Year $year'),
                                    );
                                  }),
                                ],
                                onChanged: (int? value) {
                                  setState(() => _selectedYear = value);
                                },
                              ),
                            ],
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              'Preferred Wallet Currency',
                              style: textTheme.titleSmall,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            DropdownButtonFormField<String>(
                              isExpanded: true,
                              initialValue: _selectedCurrency,
                              items: CurrencyOption.supported.map((
                                CurrencyOption option,
                              ) {
                                return DropdownMenuItem<String>(
                                  value: option.code,
                                  child: Text(
                                    '${option.code} (${option.symbol}) — ${option.name}',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                              }).toList(),
                              onChanged: (String? code) {
                                if (code != null) {
                                  setState(() => _selectedCurrency = code);
                                }
                              },
                            ),
                            const SizedBox(height: AppSpacing.md),
                            UniSphereTextField(
                              label: 'Short Bio (Optional)',
                              controller: _bioController,
                              hintText:
                                  'Academic interests, study goals, or skills...',
                              maxLines: 3,
                              validator: (String? v) =>
                                  Validators.optionalMaxLength(
                                    v,
                                    fieldName: 'Bio',
                                    maxLength: 500,
                                  ),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            UniSphereButton(
                              label: widget.isInitialSetup
                                  ? 'Save & Enter UniSphere'
                                  : 'Save Changes',
                              icon: Icons.check_rounded,
                              isLoading: _isSaving,
                              expand: true,
                              onPressed: () => _saveProfile(profile),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
