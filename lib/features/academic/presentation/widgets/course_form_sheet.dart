import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/errors/app_exception.dart';
import 'package:unisphere/core/utils/validators.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/core/widgets/unisphere_text_field.dart';
import 'package:unisphere/features/academic/domain/entities/course_entity.dart';
import 'package:unisphere/features/academic/presentation/providers/academic_providers.dart';
import 'package:uuid/uuid.dart';

/// Modal bottom sheet for creating or editing a [CourseEntity].
class CourseFormSheet extends ConsumerStatefulWidget {
  const CourseFormSheet({
    this.existingCourse,
    super.key,
  });

  final CourseEntity? existingCourse;

  static Future<CourseEntity?> show(
    BuildContext context, {
    CourseEntity? existingCourse,
  }) {
    return showModalBottomSheet<CourseEntity>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => CourseFormSheet(existingCourse: existingCourse),
    );
  }

  @override
  ConsumerState<CourseFormSheet> createState() => _CourseFormSheetState();
}

class _CourseFormSheetState extends ConsumerState<CourseFormSheet> {
  static const Uuid _uuid = Uuid();

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _codeController;
  late final TextEditingController _nameController;
  late final TextEditingController _creditsController;
  late final TextEditingController _professorController;
  late final TextEditingController _professorEmailController;
  late final TextEditingController _descriptionController;

  late String _selectedColorHex;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final CourseEntity? existing = widget.existingCourse;
    _codeController = TextEditingController(text: existing?.courseCode ?? '');
    _nameController = TextEditingController(text: existing?.name ?? '');
    _creditsController = TextEditingController(
      text: (existing?.credits ?? 3.0).toString(),
    );
    _professorController = TextEditingController(
      text: existing?.professorName ?? '',
    );
    _professorEmailController = TextEditingController(
      text: existing?.professorEmail ?? '',
    );
    _descriptionController = TextEditingController(
      text: existing?.description ?? '',
    );
    _selectedColorHex =
        existing?.colorHex ?? CourseEntity.paletteHexOptions.first;
  }

  @override
  void dispose() {
    _codeController.dispose();
    _nameController.dispose();
    _creditsController.dispose();
    _professorController.dispose();
    _professorEmailController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  String? _validateCredits(String? raw) {
    final double? parsed = double.tryParse((raw ?? '').trim());
    if (parsed == null || parsed < 0 || parsed > 30) {
      return 'Enter valid credits between 0 and 30.';
    }
    return null;
  }

  String? _validateOptionalEmail(String? raw) {
    final String trimmed = (raw ?? '').trim();
    if (trimmed.isEmpty) {
      return null;
    }
    return Validators.email(trimmed);
  }

  Future<void> _submit() async {
    setState(() => _errorMessage = null);
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    setState(() => _isSaving = true);
    try {
      final String userId = ref.read(academicRepositoryProvider).activeUserId;
      final CourseEntity draft = CourseEntity(
        id: widget.existingCourse?.id ?? _uuid.v4(),
        userId: userId,
        courseCode: _codeController.text.trim(),
        name: _nameController.text.trim(),
        credits: double.parse(_creditsController.text.trim()),
        professorName: _professorController.text.trim(),
        professorEmail: _professorEmailController.text.trim(),
        description: _descriptionController.text.trim(),
        colorHex: _selectedColorHex,
      );

      final CourseEntity saved = await ref
          .read(coursesProvider.notifier)
          .saveCourse(draft);

      if (mounted) {
        Navigator.of(context).pop(saved);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = error is AppException
              ? error.message
              : error.toString();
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
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.xl + bottomInset,
        ),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                widget.existingCourse == null ? 'Add Course' : 'Edit Course',
                style: textTheme.headlineSmall,
              ),
              const SizedBox(height: AppSpacing.md),
              if (_errorMessage != null) ...<Widget>[
                Text(
                  _errorMessage!,
                  style: textTheme.bodySmall?.copyWith(color: scheme.error),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    flex: 3,
                    child: UniSphereTextField(
                      label: 'Course Code (Optional)',
                      controller: _codeController,
                      hintText: 'CS301',
                      validator: (String? v) => Validators.optionalMaxLength(
                        v,
                        fieldName: 'Course code',
                        maxLength: 32,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    flex: 2,
                    child: UniSphereTextField(
                      label: 'Credits',
                      controller: _creditsController,
                      hintText: '3.0',
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      validator: _validateCredits,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              UniSphereTextField(
                label: 'Course Name',
                controller: _nameController,
                hintText: 'Algorithms & Data Structures',
                prefixIcon: Icons.menu_book_rounded,
                validator: (String? v) => Validators.requiredText(
                  v,
                  fieldName: 'Course name',
                  maxLength: 160,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              UniSphereTextField(
                label: 'Professor Name',
                controller: _professorController,
                hintText: 'Dr. Elena Rostova',
                prefixIcon: Icons.person_outline_rounded,
                validator: (String? v) => Validators.requiredText(
                  v,
                  fieldName: 'Professor name',
                  maxLength: 120,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              UniSphereTextField(
                label: 'Professor Email (Optional)',
                controller: _professorEmailController,
                hintText: 'professor@university.edu',
                prefixIcon: Icons.alternate_email_rounded,
                keyboardType: TextInputType.emailAddress,
                validator: _validateOptionalEmail,
              ),
              const SizedBox(height: AppSpacing.md),
              UniSphereTextField(
                label: 'Course Description (Optional)',
                controller: _descriptionController,
                hintText: 'Syllabus summary, office hours, or grading notes...',
                maxLines: 3,
                validator: (String? v) => Validators.optionalMaxLength(
                  v,
                  fieldName: 'Description',
                  maxLength: 1000,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text('Course Color Tag', style: textTheme.titleSmall),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: CourseEntity.paletteHexOptions.map((String hex) {
                  final Color swatch = Color(
                    int.parse('FF${hex.replaceFirst('#', '')}', radix: 16),
                  );
                  final bool selected = _selectedColorHex == hex;
                  return InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => setState(() => _selectedColorHex = hex),
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: swatch,
                        shape: BoxShape.circle,
                        border: selected
                            ? Border.all(color: scheme.onSurface, width: 2.5)
                            : null,
                      ),
                      child: selected
                          ? const Icon(
                              Icons.check_rounded,
                              size: 18,
                              color: Colors.white,
                            )
                          : null,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: AppSpacing.lg),
              UniSphereButton(
                label: widget.existingCourse == null
                    ? 'Save Course'
                    : 'Update Course',
                icon: Icons.check_rounded,
                isLoading: _isSaving,
                expand: true,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
