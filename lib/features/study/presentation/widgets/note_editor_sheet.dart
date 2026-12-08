import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/utils/validators.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/core/widgets/unisphere_text_field.dart';
import 'package:unisphere/features/academic/domain/entities/course_entity.dart';
import 'package:unisphere/features/study/domain/entities/study_entities.dart';
import 'package:unisphere/features/study/presentation/providers/study_providers.dart';
import 'package:uuid/uuid.dart';

/// Modal bottom sheet for creating or editing a digital [StudyNoteEntity].
class NoteEditorSheet extends ConsumerStatefulWidget {
  const NoteEditorSheet({
    required this.courses,
    this.existingNote,
    this.preselectedCourse,
    super.key,
  });

  final List<CourseEntity> courses;
  final StudyNoteEntity? existingNote;
  final CourseEntity? preselectedCourse;

  static Future<StudyNoteEntity?> show(
    BuildContext context, {
    required List<CourseEntity> courses,
    StudyNoteEntity? existingNote,
    CourseEntity? preselectedCourse,
  }) {
    return showModalBottomSheet<StudyNoteEntity>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => NoteEditorSheet(
        courses: courses,
        existingNote: existingNote,
        preselectedCourse: preselectedCourse,
      ),
    );
  }

  @override
  ConsumerState<NoteEditorSheet> createState() => _NoteEditorSheetState();
}

class _NoteEditorSheetState extends ConsumerState<NoteEditorSheet> {
  static const Uuid _uuid = Uuid();

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  String? _selectedCourseId;
  late final TextEditingController _subjectController;
  late final TextEditingController _titleController;
  late final TextEditingController _contentController;
  late bool _isPinned;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final StudyNoteEntity? existing = widget.existingNote;
    final CourseEntity? pre = widget.preselectedCourse;
    _selectedCourseId = existing?.courseId ?? pre?.id;
    _subjectController = TextEditingController(
      text: existing?.subjectName ?? pre?.name ?? 'General',
    );
    _titleController = TextEditingController(text: existing?.title ?? '');
    _contentController = TextEditingController(text: existing?.content ?? '');
    _isPinned = existing?.isPinned ?? false;
  }

  @override
  void dispose() {
    _subjectController.dispose();
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    setState(() => _isSaving = true);
    try {
      final String userId = ref.read(studyRepositoryProvider).activeUserId;
      final StudyNoteEntity draft = StudyNoteEntity(
        id: widget.existingNote?.id ?? _uuid.v4(),
        userId: userId,
        courseId: _selectedCourseId,
        subjectName: _subjectController.text.trim(),
        title: _titleController.text.trim(),
        content: _contentController.text,
        isPinned: _isPinned,
        updatedAt: DateTime.now(),
        createdAt: widget.existingNote?.createdAt ?? DateTime.now(),
      );

      final StudyNoteEntity saved = await ref
          .read(studyNotesProvider.notifier)
          .saveNote(draft);
      if (mounted) {
        Navigator.of(context).pop(saved);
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
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      widget.existingNote == null ? 'New Study Note' : 'Edit Note',
                      style: textTheme.headlineSmall,
                    ),
                  ),
                  IconButton(
                    tooltip: _isPinned ? 'Unpin note' : 'Pin note',
                    onPressed: () => setState(() => _isPinned = !_isPinned),
                    icon: Icon(
                      _isPinned
                          ? Icons.push_pin_rounded
                          : Icons.push_pin_outlined,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              if (widget.courses.isNotEmpty) ...<Widget>[
                Text('Linked Course (Optional)', style: textTheme.titleSmall),
                const SizedBox(height: AppSpacing.xs),
                DropdownButtonFormField<String?>(
                  isExpanded: true,
                  initialValue: widget.courses.any(
                    (CourseEntity c) => c.id == _selectedCourseId,
                  )
                      ? _selectedCourseId
                      : null,
                  items: <DropdownMenuItem<String?>>[
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('No linked course (Custom Subject)'),
                    ),
                    ...widget.courses.map((CourseEntity c) {
                      return DropdownMenuItem<String?>(
                        value: c.id,
                        child: Text(
                          c.displayTitle,
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }),
                  ],
                  onChanged: (String? id) {
                    setState(() {
                      _selectedCourseId = id;
                      if (id != null) {
                        final CourseEntity chosen = widget.courses.firstWhere(
                          (CourseEntity c) => c.id == id,
                        );
                        _subjectController.text = chosen.name;
                      }
                    });
                  },
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              UniSphereTextField(
                label: 'Subject / Topic',
                controller: _subjectController,
                prefixIcon: Icons.label_outline_rounded,
                validator: (String? v) => Validators.requiredText(
                  v,
                  fieldName: 'Subject',
                  minLength: 1,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              UniSphereTextField(
                label: 'Note Title',
                controller: _titleController,
                hintText: 'Lecture 4: Dynamic Programming',
                prefixIcon: Icons.title_rounded,
                validator: (String? v) => Validators.requiredText(
                  v,
                  fieldName: 'Title',
                  minLength: 1,
                  maxLength: 200,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              UniSphereTextField(
                label: 'Note Content',
                controller: _contentController,
                hintText: 'Write key concepts, formulas, and summaries...',
                maxLines: 7,
                validator: (String? v) => Validators.requiredText(
                  v,
                  fieldName: 'Note content',
                  minLength: 1,
                  maxLength: 50000,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              UniSphereButton(
                label: 'Save Note',
                icon: Icons.check_rounded,
                isLoading: _isSaving,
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
