import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/errors/app_exception.dart';
import 'package:unisphere/core/utils/validators.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/core/widgets/unisphere_text_field.dart';
import 'package:unisphere/features/academic/domain/entities/attendance_entity.dart';
import 'package:unisphere/features/academic/domain/entities/course_entity.dart';
import 'package:unisphere/features/academic/presentation/providers/academic_providers.dart';
import 'package:uuid/uuid.dart';

/// Modal bottom sheet for recording Present, Late, or Absent attendance.
class AttendanceFormSheet extends ConsumerStatefulWidget {
  const AttendanceFormSheet({
    required this.courses,
    this.existingRecord,
    this.preselectedCourseId,
    super.key,
  });

  final List<CourseEntity> courses;
  final AttendanceRecordEntity? existingRecord;
  final String? preselectedCourseId;

  static Future<AttendanceRecordEntity?> show(
    BuildContext context, {
    required List<CourseEntity> courses,
    AttendanceRecordEntity? existingRecord,
    String? preselectedCourseId,
  }) {
    return showModalBottomSheet<AttendanceRecordEntity>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => AttendanceFormSheet(
        courses: courses,
        existingRecord: existingRecord,
        preselectedCourseId: preselectedCourseId,
      ),
    );
  }

  @override
  ConsumerState<AttendanceFormSheet> createState() =>
      _AttendanceFormSheetState();
}

class _AttendanceFormSheetState extends ConsumerState<AttendanceFormSheet> {
  static const Uuid _uuid = Uuid();

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late String _selectedCourseId;
  late DateTime _sessionDate;
  late AttendanceStatus _status;
  late final TextEditingController _noteController;

  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final AttendanceRecordEntity? existing = widget.existingRecord;
    _selectedCourseId =
        existing?.courseId ??
        widget.preselectedCourseId ??
        widget.courses.first.id;
    final DateTime now = DateTime.now();
    _sessionDate =
        existing?.sessionDate ?? DateTime(now.year, now.month, now.day);
    _status = existing?.status ?? AttendanceStatus.present;
    _noteController = TextEditingController(text: existing?.note ?? '');
  }

  @override
  void dispose() {
    _noteController.dispose();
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

  Future<void> _pickDate() async {
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _sessionDate,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 1),
    );
    if (picked != null) {
      setState(() {
        _sessionDate = DateTime(picked.year, picked.month, picked.day);
      });
    }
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
      final AttendanceRecordEntity draft = AttendanceRecordEntity(
        id: widget.existingRecord?.id ?? _uuid.v4(),
        userId: userId,
        courseId: course.id,
        courseName: course.name,
        sessionDate: _sessionDate,
        status: _status,
        note: _noteController.text.trim(),
      );

      final AttendanceRecordEntity saved = await ref
          .read(attendanceProvider.notifier)
          .saveRecord(draft);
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
                widget.existingRecord == null
                    ? 'Record Attendance'
                    : 'Edit Attendance Record',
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
                    setState(() => _selectedCourseId = value);
                  }
                },
              ),
              const SizedBox(height: AppSpacing.md),
              OutlinedButton.icon(
                onPressed: _pickDate,
                icon: const Icon(Icons.calendar_today_outlined, size: 18),
                label: Text(
                  'Date: ${DateFormat('EEEE, MMM d, yyyy').format(_sessionDate)}',
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text('Attendance Status', style: textTheme.titleSmall),
              const SizedBox(height: AppSpacing.xs),
              SegmentedButton<AttendanceStatus>(
                segments: const <ButtonSegment<AttendanceStatus>>[
                  ButtonSegment<AttendanceStatus>(
                    value: AttendanceStatus.present,
                    icon: Icon(Icons.check_circle_outline_rounded, size: 18),
                    label: Text('Present'),
                  ),
                  ButtonSegment<AttendanceStatus>(
                    value: AttendanceStatus.late,
                    icon: Icon(Icons.access_time_rounded, size: 18),
                    label: Text('Late'),
                  ),
                  ButtonSegment<AttendanceStatus>(
                    value: AttendanceStatus.absent,
                    icon: Icon(Icons.cancel_outlined, size: 18),
                    label: Text('Absent'),
                  ),
                ],
                selected: <AttendanceStatus>{_status},
                onSelectionChanged: (Set<AttendanceStatus> selection) {
                  setState(() => _status = selection.first);
                },
              ),
              const SizedBox(height: AppSpacing.md),
              UniSphereTextField(
                label: 'Note (Optional)',
                controller: _noteController,
                hintText: 'Excused medical absence, lab session, etc.',
                validator: (String? v) => Validators.optionalMaxLength(
                  v,
                  fieldName: 'Note',
                  maxLength: 300,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              UniSphereButton(
                label: widget.existingRecord == null
                    ? 'Save Attendance'
                    : 'Update Attendance',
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
