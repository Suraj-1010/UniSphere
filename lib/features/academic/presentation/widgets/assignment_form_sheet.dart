import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/errors/app_exception.dart';
import 'package:unisphere/core/utils/date_time_formatter.dart';
import 'package:unisphere/core/utils/validators.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/core/widgets/unisphere_text_field.dart';
import 'package:unisphere/features/academic/domain/entities/assignment_entity.dart';
import 'package:unisphere/features/academic/domain/entities/course_entity.dart';
import 'package:unisphere/features/academic/presentation/providers/academic_providers.dart';
import 'package:uuid/uuid.dart';

/// Modal bottom sheet for creating or editing an [AssignmentEntity].
class AssignmentFormSheet extends ConsumerStatefulWidget {
  const AssignmentFormSheet({
    required this.courses,
    this.existingAssignment,
    this.preselectedCourseId,
    super.key,
  });

  final List<CourseEntity> courses;
  final AssignmentEntity? existingAssignment;
  final String? preselectedCourseId;

  static Future<AssignmentEntity?> show(
    BuildContext context, {
    required List<CourseEntity> courses,
    AssignmentEntity? existingAssignment,
    String? preselectedCourseId,
  }) {
    return showModalBottomSheet<AssignmentEntity>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => AssignmentFormSheet(
        courses: courses,
        existingAssignment: existingAssignment,
        preselectedCourseId: preselectedCourseId,
      ),
    );
  }

  @override
  ConsumerState<AssignmentFormSheet> createState() =>
      _AssignmentFormSheetState();
}

class _AssignmentFormSheetState extends ConsumerState<AssignmentFormSheet> {
  static const Uuid _uuid = Uuid();

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late String _selectedCourseId;
  late bool _isExam;
  late DateTime _dueDate;
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;

  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final AssignmentEntity? existing = widget.existingAssignment;
    _selectedCourseId =
        existing?.courseId ??
        widget.preselectedCourseId ??
        widget.courses.first.id;
    _isExam = existing?.isExam ?? false;
    _dueDate =
        existing?.dueDate ??
        DateTime.now()
            .add(const Duration(days: 3))
            .copyWith(hour: 23, minute: 59, second: 0, millisecond: 0);
    _titleController = TextEditingController(text: existing?.title ?? '');
    _descriptionController = TextEditingController(
      text: existing?.description ?? '',
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  CourseEntity _findCourse(String id) {
    for (final CourseEntity c in widget.courses) {
      if (c.id == id) {
        return c;
      }
    }
    return widget.courses.first;
  }

  Future<void> _pickDueDateTime() async {
    final DateTime now = DateTime.now();
    final DateTime? date = await showDatePicker(
      context: context,
      initialDate: _dueDate,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
    );
    if (date == null || !mounted) {
      return;
    }
    final TimeOfDay? time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_dueDate),
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _dueDate = DateTime(
        date.year,
        date.month,
        date.day,
        time?.hour ?? _dueDate.hour,
        time?.minute ?? _dueDate.minute,
      );
    });
  }

  Future<void> _submit() async {
    setState(() => _errorMessage = null);
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    setState(() => _isSaving = true);
    try {
      final CourseEntity course = _findCourse(_selectedCourseId);
      final String userId = ref.read(academicRepositoryProvider).activeUserId;
      final AssignmentEntity draft = AssignmentEntity(
        id: widget.existingAssignment?.id ?? _uuid.v4(),
        userId: userId,
        courseId: course.id,
        courseName: course.name,
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        dueDate: _dueDate,
        isExam: _isExam,
        isCompleted: widget.existingAssignment?.isCompleted ?? false,
        completedAt: widget.existingAssignment?.completedAt,
      );

      final AssignmentEntity saved = await ref
          .read(assignmentsProvider.notifier)
          .saveAssignment(draft);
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
                widget.existingAssignment == null
                    ? 'Create Assignment / Exam'
                    : 'Edit Assignment / Exam',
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
              SegmentedButton<bool>(
                segments: const <ButtonSegment<bool>>[
                  ButtonSegment<bool>(
                    value: false,
                    icon: Icon(Icons.assignment_outlined, size: 18),
                    label: Text('Assignment'),
                  ),
                  ButtonSegment<bool>(
                    value: true,
                    icon: Icon(Icons.school_outlined, size: 18),
                    label: Text('Examination'),
                  ),
                ],
                selected: <bool>{_isExam},
                onSelectionChanged: (Set<bool> selection) {
                  setState(() => _isExam = selection.first);
                },
              ),
              const SizedBox(height: AppSpacing.md),
              Text('Course', style: textTheme.titleSmall),
              const SizedBox(height: AppSpacing.xs),
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _selectedCourseId,
                items: widget.courses.map((CourseEntity c) {
                  return DropdownMenuItem<String>(
                    value: c.id,
                    child: Text(
                      c.displayTitle,
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                }).toList(),
                onChanged: (String? value) {
                  if (value != null) {
                    setState(() => _selectedCourseId = value);
                  }
                },
              ),
              const SizedBox(height: AppSpacing.md),
              UniSphereTextField(
                label: 'Title',
                controller: _titleController,
                hintText: _isExam
                    ? 'Midterm Examination'
                    : 'Problem Set 3: Graph Algorithms',
                prefixIcon: Icons.title_rounded,
                validator: (String? v) => Validators.requiredText(
                  v,
                  fieldName: 'Title',
                  maxLength: 200,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              OutlinedButton.icon(
                onPressed: _pickDueDateTime,
                icon: const Icon(Icons.event_outlined, size: 18),
                label: Text(
                  'Deadline: ${DateTimeFormatter.formatShortDateTime(_dueDate)}',
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              UniSphereTextField(
                label: 'Description (Optional)',
                controller: _descriptionController,
                hintText: 'Submission instructions, chapters, or rubric...',
                maxLines: 3,
                validator: (String? v) => Validators.optionalMaxLength(
                  v,
                  fieldName: 'Description',
                  maxLength: 2000,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              UniSphereButton(
                label: widget.existingAssignment == null
                    ? 'Save Deadline'
                    : 'Update Deadline',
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
