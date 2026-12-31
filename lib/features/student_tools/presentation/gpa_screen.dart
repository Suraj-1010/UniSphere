import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:unisphere/app/frame/app_frame.dart';
import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/utils/responsive_layout.dart';
import 'package:unisphere/core/widgets/adaptive_sheet.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/features/academic/domain/entities/course_entity.dart';
import 'package:unisphere/features/academic/presentation/providers/academic_providers.dart';
import 'package:unisphere/features/student_tools/domain/gpa_calculator.dart';
import 'package:unisphere/features/student_tools/presentation/student_tools_providers.dart';

/// Semester and overall GPA, and what a final exam has to bring.
class GpaScreen extends ConsumerWidget {
  const GpaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool wide = ResponsiveLayout.screenWidthOf(context) >= 880;
    const Widget semester = _SemesterCard();
    const Widget side = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _ResultCard(),
        SizedBox(height: AppSpacing.md),
        _FinalExamCard(),
      ],
    );

    return Scaffold(
      appBar: AppBar(
        leading: appBarFallbackLeading(context, AppRoutes.home),
        title: const Text('GPA Calculator'),
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: wide ? 1000 : 640),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: wide
                  ? const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(flex: 3, child: semester),
                        SizedBox(width: AppSpacing.md),
                        Expanded(flex: 2, child: side),
                      ],
                    )
                  : const Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        _ResultCard(),
                        SizedBox(height: AppSpacing.md),
                        semester,
                        SizedBox(height: AppSpacing.md),
                        _FinalExamCard(),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ResultCard extends ConsumerWidget {
  const _ResultCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final GpaSheet sheet = ref.watch(gpaSheetProvider);
    final TextTheme text = Theme.of(context).textTheme;
    final double? semester = GpaCalculator.semester(
      sheet.courses,
      sheet.scale,
    );
    final double? overall = sheet.previousCredits > 0
        ? GpaCalculator.cumulative(
            sheet.courses,
            sheet.scale,
            previousGpa: sheet.previousGpa,
            previousCredits: sheet.previousCredits,
          )
        : null;

    Widget figure(String label, double? value, {bool marked = false}) =>
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(label, style: text.titleSmall),
              const SizedBox(height: 4),
              Container(
                padding: marked && value != null
                    ? const EdgeInsets.symmetric(horizontal: 8)
                    : EdgeInsets.zero,
                decoration: marked && value != null
                    ? BoxDecoration(
                        color: AppColors.marker,
                        borderRadius: BorderRadius.circular(10),
                      )
                    : null,
                child: Text(
                  value?.toStringAsFixed(2) ?? '–',
                  style: text.displaySmall?.copyWith(
                    color: marked && value != null ? AppColors.onMarker : null,
                  ),
                ),
              ),
            ],
          ),
        );

    return UniSphereCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              figure('This semester', semester, marked: true),
              const SizedBox(width: 12),
              figure('Overall', overall),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: <Widget>[
              Expanded(
                child: _NumberField(
                  label: 'Earlier GPA',
                  value: sheet.previousGpa,
                  max: sheet.scale.max,
                  onChanged: (double v) => ref
                      .read(gpaSheetProvider.notifier)
                      .change(sheet.copyWith(previousGpa: v)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _NumberField(
                  label: 'Credits',
                  value: sheet.previousCredits,
                  max: 400,
                  onChanged: (double v) => ref
                      .read(gpaSheetProvider.notifier)
                      .change(sheet.copyWith(previousCredits: v)),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Add earlier semesters to see your overall GPA. Saved on this device only.',
            style: text.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// Numbers only, clamped to 0..[max]; empty counts as zero.
class _NumberField extends StatefulWidget {
  const _NumberField({
    required this.label,
    required this.value,
    required this.max,
    required this.onChanged,
    this.suffix,
  });

  final String label;
  final double value;
  final double max;
  final ValueChanged<double> onChanged;
  final String? suffix;

  static String format(double v) =>
      v == 0 ? '' : v.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');

  @override
  State<_NumberField> createState() => _NumberFieldState();
}

class _NumberFieldState extends State<_NumberField> {
  late final TextEditingController _text = TextEditingController(
    text: _NumberField.format(widget.value),
  );
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _changed(String raw) {
    final double? v = raw.trim().isEmpty
        ? 0
        : double.tryParse(raw.trim().replaceAll(',', '.'));
    final bool valid = v != null && v >= 0 && v <= widget.max;
    setState(
      () => _error = valid ? null : '0 to ${_NumberField.format(widget.max)}',
    );
    if (valid) {
      widget.onChanged(v);
    }
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _text,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    onChanged: _changed,
    decoration: InputDecoration(
      labelText: widget.label,
      hintText: '0',
      suffixText: widget.suffix,
      errorText: _error,
      isDense: true,
    ),
  );
}

class _SemesterCard extends ConsumerWidget {
  const _SemesterCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final GpaSheet sheet = ref.watch(gpaSheetProvider);
    final GpaSheetNotifier notifier = ref.read(gpaSheetProvider.notifier);
    final TextTheme text = Theme.of(context).textTheme;
    final Set<String> names = sheet.courses
        .map((GradedCourse c) => c.name)
        .toSet();
    final List<CourseEntity> importable =
        (ref.watch(coursesProvider).value ?? const <CourseEntity>[])
            .where((CourseEntity c) => !names.contains(c.name))
            .toList();

    return UniSphereCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('Courses', style: text.titleLarge),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: 6,
            children: <Widget>[
              for (final GradeScale s in GradeScale.values)
                ChoiceChip(
                  showCheckmark: false,
                  label: Text(s.label),
                  selected: sheet.scale == s,
                  onSelected: (_) => notifier.change(sheet.copyWith(scale: s)),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          if (sheet.courses.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Text(
                'Add a course, then pick its grade.',
                style: text.bodyMedium,
              ),
            ),
          for (final (int i, GradedCourse c) in sheet.courses.indexed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => _editCourse(context, ref, index: i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              c.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.titleSmall,
                            ),
                            Text(
                              c.credits == 1
                                  ? '1 credit'
                                  : '${_NumberField.format(c.credits)} credits',
                              style: text.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  DropdownButton<String>(
                    // A letter from the other scale has no meaning here.
                    value: sheet.scale.pointsFor(c.letter) == null
                        ? null
                        : c.letter,
                    hint: const Text('Grade'),
                    underline: const SizedBox.shrink(),
                    items: <DropdownMenuItem<String>>[
                      for (final GradeStep g in sheet.scale.steps)
                        DropdownMenuItem<String>(
                          value: g.letter,
                          child: Text(g.letter),
                        ),
                    ],
                    onChanged: (String? letter) => notifier.setCourse(
                      i,
                      GradedCourse(
                        name: c.name,
                        credits: c.credits,
                        letter: letter,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Remove ${c.name}',
                    onPressed: () => notifier.removeCourse(i),
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
                ],
              ),
            ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: <Widget>[
              OutlinedButton.icon(
                onPressed: () => _editCourse(context, ref),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add course'),
              ),
              if (importable.isNotEmpty)
                TextButton(
                  onPressed: () => notifier.addCourses(
                    importable.map(
                      (CourseEntity c) =>
                          GradedCourse(name: c.name, credits: c.credits),
                    ),
                  ),
                  child: Text(
                    importable.length == 1
                        ? 'Use my enrolled course'
                        : 'Use my ${importable.length} enrolled courses',
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _editCourse(BuildContext context, WidgetRef ref, {int? index}) =>
      showAdaptiveSheet<void>(
        context,
        maxWidth: 420,
        builder: (_) => _CourseSheet(index),
      );
}

class _CourseSheet extends ConsumerStatefulWidget {
  const _CourseSheet(this.index);

  /// Null adds a new course.
  final int? index;

  @override
  ConsumerState<_CourseSheet> createState() => _CourseSheetState();
}

class _CourseSheetState extends ConsumerState<_CourseSheet> {
  late final GradedCourse? _original = widget.index == null
      ? null
      : ref.read(gpaSheetProvider).courses[widget.index!];
  late final TextEditingController _name = TextEditingController(
    text: _original?.name,
  );
  late double _credits = _original?.credits ?? 3;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    final GpaSheetNotifier sheet = ref.read(gpaSheetProvider.notifier);
    final int? index = widget.index;
    final GradedCourse course = GradedCourse(
      name: _name.text.trim(),
      credits: _credits,
      letter: _original?.letter,
    );
    if (index == null) {
      sheet.addCourses(<GradedCourse>[course]).ignore();
    } else {
      sheet.setCourse(index, course).ignore();
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => SheetBody(
    title: _original == null ? 'Add course' : 'Edit course',
    children: <Widget>[
      TextField(
        controller: _name,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(labelText: 'Course name'),
      ),
      const SizedBox(height: AppSpacing.md),
      _NumberField(
        label: 'Credits',
        value: _credits,
        max: 60,
        onChanged: (double v) => setState(() => _credits = v),
      ),
      const SizedBox(height: AppSpacing.md),
      UniSphereButton(
        label: _original == null ? 'Add course' : 'Save course',
        expand: true,
        onPressed: _name.text.trim().isEmpty || _credits <= 0 ? null : _save,
      ),
    ],
  );
}

class _FinalExamCard extends StatefulWidget {
  const _FinalExamCard();

  @override
  State<_FinalExamCard> createState() => _FinalExamCardState();
}

class _FinalExamCardState extends State<_FinalExamCard> {
  double _current = 78;
  double _target = 80;
  double _weight = 40;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final double? needed = _weight <= 0
        ? null
        : GpaCalculator.neededOnFinal(
            current: _current,
            target: _target,
            finalWeight: _weight,
          );
    final String answer = switch (needed) {
      null => 'Enter how much the final is worth.',
      <= 0 => 'You already have it, whatever happens in the final.',
      > 100 =>
        'You would need ${needed.toStringAsFixed(1)}%, so aim for a lower target.',
      _ => 'You need ${needed.toStringAsFixed(1)}% on the final.',
    };

    return UniSphereCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('What do I need on the final?', style: text.titleLarge),
          const SizedBox(height: AppSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: _NumberField(
                  label: 'So far',
                  value: _current,
                  max: 100,
                  suffix: '%',
                  onChanged: (double v) => setState(() => _current = v),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _NumberField(
                  label: 'Target',
                  value: _target,
                  max: 100,
                  suffix: '%',
                  onChanged: (double v) => setState(() => _target = v),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _NumberField(
                  label: 'Final is',
                  value: _weight,
                  max: 100,
                  suffix: '%',
                  onChanged: (double v) => setState(() => _weight = v),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Semantics(
            liveRegion: true,
            child: Text(answer, style: text.titleMedium),
          ),
        ],
      ),
    );
  }
}
