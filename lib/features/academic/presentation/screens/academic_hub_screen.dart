import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/utils/responsive_layout.dart';
import 'package:unisphere/core/widgets/unisphere_loading_indicator.dart';
import 'package:unisphere/features/academic/domain/entities/assignment_entity.dart';
import 'package:unisphere/features/academic/domain/entities/attendance_entity.dart';
import 'package:unisphere/features/academic/domain/entities/class_schedule_entity.dart';
import 'package:unisphere/features/academic/domain/entities/course_entity.dart';
import 'package:unisphere/features/academic/presentation/providers/academic_providers.dart';
import 'package:unisphere/features/academic/presentation/widgets/assignment_form_sheet.dart';
import 'package:unisphere/features/academic/presentation/widgets/assignments_tab_view.dart';
import 'package:unisphere/features/academic/presentation/widgets/attendance_form_sheet.dart';
import 'package:unisphere/features/academic/presentation/widgets/attendance_tab_view.dart';
import 'package:unisphere/features/academic/presentation/widgets/course_form_sheet.dart';
import 'package:unisphere/features/academic/presentation/widgets/courses_tab_view.dart';
import 'package:unisphere/features/academic/presentation/widgets/schedule_form_sheet.dart';
import 'package:unisphere/features/academic/presentation/widgets/timetable_tab_view.dart';
import 'package:unisphere/shared/widgets/status_badge.dart';

/// Primary Academic Management hub featuring Weekly Timetable, Assignment
/// Manager, Attendance Tracker, and Course Directory.
class AcademicHubScreen extends ConsumerStatefulWidget {
  const AcademicHubScreen({super.key});

  @override
  ConsumerState<AcademicHubScreen> createState() => _AcademicHubScreenState();
}

class _AcademicHubScreenState extends ConsumerState<AcademicHubScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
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

  Future<void> _onPrimaryFabPressed(List<CourseEntity> courses) async {
    if (courses.isEmpty || _tabController.index == 3) {
      await CourseFormSheet.show(context);
      return;
    }

    switch (_tabController.index) {
      case 0:
        await ScheduleFormSheet.show(context, courses: courses);
      case 1:
        await AssignmentFormSheet.show(context, courses: courses);
      case 2:
        await AttendanceFormSheet.show(context, courses: courses);
      case 3:
        await CourseFormSheet.show(context);
    }
  }

  String _fabLabel(List<CourseEntity> courses) {
    if (courses.isEmpty || _tabController.index == 3) {
      return 'Add Course';
    }
    return switch (_tabController.index) {
      0 => 'Add Class',
      1 => 'Add Deadline',
      2 => 'Log Attendance',
      _ => 'Add Course',
    };
  }

  @override
  Widget build(BuildContext context) {
    final bool isCloudBacked = ref
        .watch(academicRepositoryProvider)
        .isCloudBacked;
    final AsyncValue<List<CourseEntity>> coursesAsync = ref.watch(
      coursesProvider,
    );
    final AsyncValue<List<ClassScheduleEntity>> schedulesAsync = ref.watch(
      schedulesProvider,
    );
    final AsyncValue<List<AssignmentEntity>> assignmentsAsync = ref.watch(
      assignmentsProvider,
    );
    final AsyncValue<List<AttendanceRecordEntity>> attendanceAsync = ref.watch(
      attendanceProvider,
    );

    final List<CourseEntity> courses =
        coursesAsync.value ?? const <CourseEntity>[];
    final bool initialLoading =
        coursesAsync.isLoading && !coursesAsync.hasValue;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Academic Management'),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.md),
            child: StatusBadge(
              label: isCloudBacked ? 'Cloud Synced' : 'Local Workspace',
              color: isCloudBacked ? AppColors.success : AppColors.info,
              icon: isCloudBacked
                  ? Icons.cloud_done_outlined
                  : Icons.smartphone_rounded,
            ),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: !ResponsiveLayout.isTabletOrLarger(context),
          tabAlignment: ResponsiveLayout.isTabletOrLarger(context)
              ? TabAlignment.fill
              : TabAlignment.start,
          tabs: const <Tab>[
            Tab(icon: Icon(Icons.calendar_view_week_rounded), text: 'Timetable'),
            Tab(icon: Icon(Icons.assignment_outlined), text: 'Assignments'),
            Tab(icon: Icon(Icons.how_to_reg_outlined), text: 'Attendance'),
            Tab(icon: Icon(Icons.menu_book_rounded), text: 'Courses'),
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
            child: initialLoading
                ? const UniSphereLoadingIndicator(
                    message: 'Loading academic workspace...',
                  )
                : TabBarView(
                    controller: _tabController,
                    children: <Widget>[
                      TimetableTabView(
                        courses: courses,
                        schedules:
                            schedulesAsync.value ??
                            const <ClassScheduleEntity>[],
                      ),
                      AssignmentsTabView(
                        courses: courses,
                        assignments:
                            assignmentsAsync.value ??
                            const <AssignmentEntity>[],
                      ),
                      AttendanceTabView(
                        courses: courses,
                        records:
                            attendanceAsync.value ??
                            const <AttendanceRecordEntity>[],
                      ),
                      CoursesTabView(courses: courses),
                    ],
                  ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _onPrimaryFabPressed(courses),
        icon: const Icon(Icons.add_rounded),
        label: Text(_fabLabel(courses)),
      ),
    );
  }
}
