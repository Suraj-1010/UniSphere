import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:unisphere/core/services/preferences_service.dart';
import 'package:unisphere/core/utils/local_json_store.dart';
import 'package:unisphere/features/student_tools/domain/gpa_calculator.dart';
import 'package:unisphere/features/student_tools/domain/study_streak.dart';
import 'package:unisphere/features/study/domain/entities/study_entities.dart';
import 'package:unisphere/features/study/presentation/providers/study_providers.dart';

final Provider<StudyStreak> studyStreakProvider = Provider<StudyStreak>((
  Ref ref,
) {
  return StudyStreak.from(
    ref.watch(studySessionsProvider).value ?? const <StudySessionEntity>[],
    now: DateTime.now(),
  );
});

/// Everything typed into the GPA calculator.
class GpaSheet {
  const GpaSheet({
    this.scale = GradeScale.fourPoint,
    this.courses = const <GradedCourse>[],
    this.previousGpa = 0,
    this.previousCredits = 0,
  });

  final GradeScale scale;
  final List<GradedCourse> courses;
  final double previousGpa;
  final double previousCredits;

  GpaSheet copyWith({
    GradeScale? scale,
    List<GradedCourse>? courses,
    double? previousGpa,
    double? previousCredits,
  }) => GpaSheet(
    scale: scale ?? this.scale,
    courses: courses ?? this.courses,
    previousGpa: previousGpa ?? this.previousGpa,
    previousCredits: previousCredits ?? this.previousCredits,
  );
}

/// Kept on this device only.
class GpaSheetNotifier extends Notifier<GpaSheet> {
  static const String _key = 'unisphere.gpa_sheet';

  LocalJsonStore get _store =>
      LocalJsonStore(ref.read(preferencesServiceProvider).sharedPreferences);

  @override
  GpaSheet build() {
    ref.watch(preferencesServiceProvider);
    final List<Map<String, dynamic>> saved = _store.readMaps(_key);
    if (saved.isEmpty) {
      return const GpaSheet();
    }
    final Map<String, dynamic> head = saved.first;
    return GpaSheet(
      scale:
          GradeScale.values.asNameMap()[head['scale']] ?? GradeScale.fourPoint,
      previousGpa: (head['previous_gpa'] as num?)?.toDouble() ?? 0,
      previousCredits: (head['previous_credits'] as num?)?.toDouble() ?? 0,
      courses: saved.skip(1).map(GradedCourse.fromJson).toList(),
    );
  }

  Future<void> change(GpaSheet next) {
    state = next;
    return _store.write(_key, <Map<String, dynamic>>[
      <String, dynamic>{
        'scale': next.scale.name,
        'previous_gpa': next.previousGpa,
        'previous_credits': next.previousCredits,
      },
      ...next.courses.map((GradedCourse c) => c.toJson()),
    ]);
  }

  Future<void> setCourse(int index, GradedCourse course) => change(
    state.copyWith(
      courses: <GradedCourse>[
        for (final (int i, GradedCourse c) in state.courses.indexed)
          if (i == index) course else c,
      ],
    ),
  );

  Future<void> addCourses(Iterable<GradedCourse> courses) => change(
    state.copyWith(courses: <GradedCourse>[...state.courses, ...courses]),
  );

  Future<void> removeCourse(int index) => change(
    state.copyWith(
      courses: <GradedCourse>[
        for (final (int i, GradedCourse c) in state.courses.indexed)
          if (i != index) c,
      ],
    ),
  );
}

final NotifierProvider<GpaSheetNotifier, GpaSheet> gpaSheetProvider =
    NotifierProvider<GpaSheetNotifier, GpaSheet>(GpaSheetNotifier.new);
