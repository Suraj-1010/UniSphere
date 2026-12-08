import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/utils/responsive_layout.dart';
import 'package:unisphere/features/academic/domain/entities/assignment_entity.dart';
import 'package:unisphere/features/academic/domain/entities/course_entity.dart';
import 'package:unisphere/features/academic/presentation/providers/academic_providers.dart';
import 'package:unisphere/features/study/domain/entities/study_entities.dart';
import 'package:unisphere/features/study/presentation/providers/study_providers.dart';
import 'package:unisphere/features/study/presentation/widgets/flashcards_tab_view.dart';
import 'package:unisphere/features/study/presentation/widgets/focus_and_planner_tab.dart';
import 'package:unisphere/features/study/presentation/widgets/note_editor_sheet.dart';
import 'package:unisphere/features/study/presentation/widgets/notes_tab_view.dart';

/// Primary Study Hub screen combining Focus Timer & Study Planner, Digital
/// Notes, Custom Flashcard Decks, and direct access to Quiz Practice / Exams.
class StudyHubScreen extends ConsumerStatefulWidget {
  const StudyHubScreen({super.key});

  @override
  ConsumerState<StudyHubScreen> createState() => _StudyHubScreenState();
}

class _StudyHubScreenState extends ConsumerState<StudyHubScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging && mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final List<CourseEntity> courses =
        ref.watch(coursesProvider).value ?? const <CourseEntity>[];
    final List<AssignmentEntity> upcomingExams =
        (ref.watch(assignmentsProvider).value ?? const <AssignmentEntity>[])
            .where((AssignmentEntity a) => !a.isCompleted && a.isExam)
            .toList()
          ..sort(
            (AssignmentEntity a, AssignmentEntity b) =>
                a.dueDate.compareTo(b.dueDate),
          );
    final List<StudyNoteEntity> notes =
        ref.watch(studyNotesProvider).value ?? const <StudyNoteEntity>[];
    final List<FlashcardEntity> flashcards =
        ref.watch(flashcardsProvider).value ?? const <FlashcardEntity>[];
    final List<StudyPlanTask> plannerTasks =
        ref.watch(studyPlannerProvider).value ?? const <StudyPlanTask>[];
    final StudyAnalyticsSummary analytics = ref.watch(studyAnalyticsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Study Hub'),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.xs),
            child: TextButton.icon(
              onPressed: () => context.push(AppRoutes.examinations),
              icon: const Icon(Icons.quiz_outlined, size: 18),
              label: const Text('Quizzes & Exams'),
            ),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const <Tab>[
            Tab(icon: Icon(Icons.timer_outlined), text: 'Focus & Plan'),
            Tab(icon: Icon(Icons.edit_note_rounded), text: 'Notes'),
            Tab(icon: Icon(Icons.style_outlined), text: 'Flashcards'),
          ],
        ),
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: ResponsiveLayout.maxContentWidth,
            ),
            child: TabBarView(
              controller: _tabController,
              children: <Widget>[
                FocusAndPlannerTab(
                  courses: courses,
                  upcomingExams: upcomingExams,
                  plannerTasks: plannerTasks,
                  analytics: analytics,
                ),
                NotesTabView(
                  notes: notes,
                  courses: courses,
                ),
                FlashcardsTabView(flashcards: flashcards),
              ],
            ),
          ),
        ),
      ),
      floatingActionButton: _tabController.index == 0
          ? null
          : FloatingActionButton.extended(
              onPressed: () {
                if (_tabController.index == 1) {
                  NoteEditorSheet.show(context, courses: courses);
                } else {
                  FlashcardsTabView.showAddCardSheet(context, ref);
                }
              },
              icon: const Icon(Icons.add_rounded),
              label: Text(
                _tabController.index == 1 ? 'New Note' : 'New Flashcard',
              ),
            ),
    );
  }
}
