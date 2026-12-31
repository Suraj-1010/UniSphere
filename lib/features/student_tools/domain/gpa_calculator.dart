/// A letter grade and what it is worth.
class GradeStep {
  const GradeStep(this.letter, this.points);

  final String letter;
  final double points;
}

enum GradeScale {
  fourPoint('4.0 scale', 4, <GradeStep>[
    GradeStep('A', 4),
    GradeStep('A-', 3.7),
    GradeStep('B+', 3.3),
    GradeStep('B', 3),
    GradeStep('B-', 2.7),
    GradeStep('C+', 2.3),
    GradeStep('C', 2),
    GradeStep('C-', 1.7),
    GradeStep('D', 1),
    GradeStep('F', 0),
  ]),
  tenPoint('10-point scale', 10, <GradeStep>[
    GradeStep('O', 10),
    GradeStep('A+', 9),
    GradeStep('A', 8),
    GradeStep('B+', 7),
    GradeStep('B', 6),
    GradeStep('C', 5),
    GradeStep('P', 4),
    GradeStep('F', 0),
  ]);

  const GradeScale(this.label, this.max, this.steps);

  final String label;
  final double max;
  final List<GradeStep> steps;

  /// Null when this scale has no such letter.
  double? pointsFor(String? letter) {
    for (final GradeStep s in steps) {
      if (s.letter == letter) {
        return s.points;
      }
    }
    return null;
  }
}

/// One row in the calculator. Without a [letter] it does not count yet.
class GradedCourse {
  const GradedCourse({required this.name, required this.credits, this.letter});

  final String name;
  final double credits;
  final String? letter;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'name': name,
        'credits': credits,
        'letter': letter,
      };

  factory GradedCourse.fromJson(Map<String, dynamic> json) => GradedCourse(
        name: (json['name'] as String?) ?? '',
        credits: (json['credits'] as num?)?.toDouble() ?? 0,
        letter: json['letter'] as String?,
      );
}

abstract final class GpaCalculator {
  /// Credit-weighted average; null until something is graded.
  static double? semester(Iterable<GradedCourse> courses, GradeScale scale) {
    final double credits = gradedCredits(courses, scale);
    return credits == 0 ? null : _points(courses, scale) / credits;
  }

  /// Folds this semester into everything before it.
  static double? cumulative(
    Iterable<GradedCourse> courses,
    GradeScale scale, {
    required double previousGpa,
    required double previousCredits,
  }) {
    final double credits = gradedCredits(courses, scale) + previousCredits;
    return credits <= 0
        ? null
        : (_points(courses, scale) + previousGpa * previousCredits) / credits;
  }

  static double gradedCredits(
    Iterable<GradedCourse> courses,
    GradeScale scale,
  ) => courses.fold(
    0,
    (double sum, GradedCourse c) =>
        scale.pointsFor(c.letter) == null ? sum : sum + c.credits,
  );

  static double _points(Iterable<GradedCourse> courses, GradeScale scale) =>
      courses.fold(
        0,
        (double sum, GradedCourse c) =>
            sum + (scale.pointsFor(c.letter) ?? 0) * c.credits,
      );

  /// Percent needed on a final worth [finalWeight] percent of the course to
  /// finish at [target], with [current] percent on everything before it. May
  /// be over 100 (out of reach) or below 0 (already secured).
  static double neededOnFinal({
    required double current,
    required double target,
    required double finalWeight,
  }) {
    assert(finalWeight > 0 && finalWeight <= 100, 'weight is a percentage');
    final double w = finalWeight / 100;
    return (target - current * (1 - w)) / w;
  }
}
