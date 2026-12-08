import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/errors/app_exception.dart';
import 'package:unisphere/core/utils/validators.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/core/widgets/unisphere_text_field.dart';
import 'package:unisphere/features/academic/domain/entities/class_schedule_entity.dart';
import 'package:unisphere/features/academic/domain/entities/course_entity.dart';
import 'package:unisphere/features/academic/presentation/providers/academic_providers.dart';
import 'package:uuid/uuid.dart';

/// Modal bottom sheet for adding or editing a weekly [ClassScheduleEntity].
class ScheduleFormSheet extends ConsumerStatefulWidget {
  const ScheduleFormSheet({
    required this.courses,
    this.existingSchedule,
    this.preselectedCourseId,
    this.initialDayOfWeek,
    super.key,
  });

  final List<CourseEntity> courses;
  final ClassScheduleEntity? existingSchedule;
  final String? preselectedCourseId;
  final int? initialDayOfWeek;

  static Future<ClassScheduleEntity?> show(
    BuildContext context, {
    required List<CourseEntity> courses,
    ClassScheduleEntity? existingSchedule,
    String? preselectedCourseId,
    int? initialDayOfWeek,
  }) {
    return showModalBottomSheet<ClassScheduleEntity>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => ScheduleFormSheet(
        courses: courses,
        existingSchedule: existingSchedule,
        preselectedCourseId: preselectedCourseId,
        initialDayOfWeek: initialDayOfWeek,
      ),
    );
  }

  @override
  ConsumerState<ScheduleFormSheet> createState() => _ScheduleFormSheetState();
}

class _ScheduleFormSheetState extends ConsumerState<ScheduleFormSheet> {
  static const Uuid _uuid = Uuid();

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late String _selectedCourseId;
  late int _selectedDayOfWeek;
  late int _startMinutes;
  late int _endMinutes;
  late final TextEditingController _professorController;
  late final TextEditingController _classroomController;

  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final ClassScheduleEntity? existing = widget.existingSchedule;
    _selectedCourseId =
        existing?.courseId ??
        widget.preselectedCourseId ??
        widget.courses.first.id;
    _selectedDayOfWeek =
        existing?.dayOfWeek ?? widget.initialDayOfWeek ?? DateTime.now().weekday;
    _startMinutes = existing?.startMinutes ?? 9 * 60;
    _endMinutes = existing?.endMinutes ?? 10 * 60 + 30;

    final CourseEntity initialCourse = _findCourse(_selectedCourseId);
    _professorController = TextEditingController(
      text: existing?.professorName ?? initialCourse.professorName,
    );
    _classroomController = TextEditingController(
      text: existing?.classroom ?? '',
    );
  }

  @override
  void dispose() {
    _professorController.dispose();
    _classroomController.dispose();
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

  Future<void> _pickTime({required bool isStart}) async {
    final int current = isStart ? _startMinutes : _endMinutes;
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
    );
    if (picked == null) {
      return;
    }
    final int minutes = picked.hour * 60 + picked.minute;
    setState(() {
      if (isStart) {
        _startMinutes = minutes;
        if (_endMinutes <= _startMinutes) {
          _endMinutes = (_startMinutes + 60).clamp(1, 1440);
        }
      } else {
        _endMinutes = minutes;
      }
    });
  }

  Future<void> _submit() async {
    setState(() => _errorMessage = null);
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    if (_endMinutes <= _startMinutes) {
      setState(() {
        _errorMessage = 'Class end time must be after start time.';
      });
      return;
    }

    setState(() => _isSaving = true);
    try {
      final CourseEntity course = _findCourse(_selectedCourseId);
      final String userId = ref.read(academicRepositoryProvider).activeUserId;
      final ClassScheduleEntity draft = ClassScheduleEntity(
        id: widget.existingSchedule?.id ?? _uuid.v4(),
        userId: userId,
        courseId: course.id,
        courseName: course.name,
        professorName: _professorController.text.trim(),
        classroom: _classroomController.text.trim(),
        dayOfWeek: _selectedDayOfWeek,
        startMinutes: _startMinutes,
        endMinutes: _endMinutes,
      );

      final ClassScheduleEntity saved = await ref
          .read(schedulesProvider.notifier)
          .saveSchedule(draft);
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
                widget.existingSchedule == null
                    ? 'Add Scheduled Class'
                    : 'Edit Scheduled Class',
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
                    final CourseEntity chosen = _findCourse(value);
                    setState(() {
                      _selectedCourseId = value;
                      _professorController.text = chosen.professorName;
                    });
                  }
                },
              ),
              const SizedBox(height: AppSpacing.md),
              Text('Day of Week', style: textTheme.titleSmall),
              const SizedBox(height: AppSpacing.xs),
              DropdownButtonFormField<int>(
                isExpanded: true,
                initialValue: _selectedDayOfWeek,
                items: List<DropdownMenuItem<int>>.generate(7, (int idx) {
                  final int day = idx + 1;
                  return DropdownMenuItem<int>(
                    value: day,
                    child: Text(ClassScheduleEntity.weekdayNames[idx]),
                  );
                }),
                onChanged: (int? day) {
                  if (day != null) {
                    setState(() => _selectedDayOfWeek = day);
                  }
                },
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickTime(isStart: true),
                      icon: const Icon(Icons.schedule_rounded, size: 18),
                      label: Text(
                        'Start: ${ClassScheduleEntity.formatMinutesOfDay(_startMinutes)}',
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickTime(isStart: false),
                      icon: const Icon(Icons.schedule_send_outlined, size: 18),
                      label: Text(
                        'End: ${ClassScheduleEntity.formatMinutesOfDay(_endMinutes)}',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              UniSphereTextField(
                label: 'Classroom / Location',
                controller: _classroomController,
                hintText: 'Room 204, Engineering Hall',
                prefixIcon: Icons.location_on_outlined,
                validator: (String? v) => Validators.requiredText(
                  v,
                  fieldName: 'Classroom',
                  minLength: 1,
                  maxLength: 120,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              UniSphereTextField(
                label: 'Professor Name',
                controller: _professorController,
                prefixIcon: Icons.person_outline_rounded,
                validator: (String? v) => Validators.requiredText(
                  v,
                  fieldName: 'Professor name',
                  maxLength: 120,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              UniSphereButton(
                label: widget.existingSchedule == null
                    ? 'Add Class to Timetable'
                    : 'Update Class Slot',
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
