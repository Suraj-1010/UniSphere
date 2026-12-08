import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/utils/date_time_formatter.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/core/widgets/unisphere_dialog.dart';
import 'package:unisphere/core/widgets/unisphere_empty_state.dart';
import 'package:unisphere/features/academic/domain/entities/course_entity.dart';
import 'package:unisphere/features/study/domain/entities/study_entities.dart';
import 'package:unisphere/features/study/presentation/providers/study_providers.dart';
import 'package:unisphere/features/study/presentation/widgets/note_editor_sheet.dart';
import 'package:unisphere/shared/widgets/status_badge.dart';

/// Subject-organized digital notes list with search, pinning, and editing.
class NotesTabView extends ConsumerStatefulWidget {
  const NotesTabView({
    required this.notes,
    required this.courses,
    super.key,
  });

  final List<StudyNoteEntity> notes;
  final List<CourseEntity> courses;

  @override
  ConsumerState<NotesTabView> createState() => _NotesTabViewState();
}

class _NotesTabViewState extends ConsumerState<NotesTabView> {
  final TextEditingController _searchController = TextEditingController();
  String _selectedSubject = 'All';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final Set<String> subjects = <String>{
      'All',
      ...widget.notes.map((StudyNoteEntity n) => n.subjectName),
    };
    if (!subjects.contains(_selectedSubject)) {
      _selectedSubject = 'All';
    }

    final String query = _searchController.text.trim().toLowerCase();
    final List<StudyNoteEntity> filtered = widget.notes.where((
      StudyNoteEntity n,
    ) {
      final bool matchesSubject =
          _selectedSubject == 'All' || n.subjectName == _selectedSubject;
      final bool matchesQuery =
          query.isEmpty ||
          n.title.toLowerCase().contains(query) ||
          n.content.toLowerCase().contains(query) ||
          n.subjectName.toLowerCase().contains(query);
      return matchesSubject && matchesQuery;
    }).toList();

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.xs,
          ),
          child: TextField(
            controller: _searchController,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Search notes by title, subject, or content...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      onPressed: () {
                        _searchController.clear();
                        setState(() {});
                      },
                      icon: const Icon(Icons.clear_rounded),
                    )
                  : null,
            ),
          ),
        ),
        if (subjects.length > 1)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xxs,
            ),
            child: Row(
              children: subjects.map((String subject) {
                return Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.xs),
                  child: ChoiceChip(
                    label: Text(subject),
                    selected: _selectedSubject == subject,
                    onSelected: (_) =>
                        setState(() => _selectedSubject = subject),
                  ),
                );
              }).toList(),
            ),
          ),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: UniSphereEmptyState(
                      icon: Icons.edit_note_rounded,
                      title: widget.notes.isEmpty
                          ? 'No study notes created yet'
                          : 'No notes match your filter',
                      description:
                          'Write clean, subject-organized lecture notes and revision summaries accessible anytime.',
                      actionLabel: 'Create First Note',
                      onAction: () => NoteEditorSheet.show(
                        context,
                        courses: widget.courses,
                      ),
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.sm,
                    AppSpacing.md,
                    96,
                  ),
                  itemCount: filtered.length,
                  itemBuilder: (BuildContext context, int index) {
                    final StudyNoteEntity note = filtered[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: UniSphereCard(
                        onTap: () => NoteEditorSheet.show(
                          context,
                          courses: widget.courses,
                          existingNote: note,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    note.title,
                                    style: textTheme.titleMedium,
                                  ),
                                ),
                                IconButton(
                                  tooltip: note.isPinned
                                      ? 'Unpin note'
                                      : 'Pin note',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => ref
                                      .read(studyNotesProvider.notifier)
                                      .togglePin(note),
                                  icon: Icon(
                                    note.isPinned
                                        ? Icons.push_pin_rounded
                                        : Icons.push_pin_outlined,
                                    size: 18,
                                    color: note.isPinned
                                        ? AppColors.primaryIndigo
                                        : null,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Delete note',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () async {
                                    final bool? ok =
                                        await UniSphereDialog.show(
                                          context,
                                          title: 'Delete "${note.title}"?',
                                          message:
                                              'This permanently deletes this note.',
                                          confirmLabel: 'Delete',
                                          isDestructive: true,
                                        );
                                    if (ok == true) {
                                      await ref
                                          .read(studyNotesProvider.notifier)
                                          .deleteNote(note.id);
                                    }
                                  },
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 18,
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              note.content,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodyMedium,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Wrap(
                              spacing: AppSpacing.xs,
                              runSpacing: AppSpacing.xxs,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: <Widget>[
                                StatusBadge(
                                  label: note.subjectName,
                                  color: AppColors.primaryIndigo,
                                  icon: Icons.folder_outlined,
                                ),
                                Text(
                                  'Updated ${DateTimeFormatter.formatShortDateTime(note.updatedAt)}',
                                  style: textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
