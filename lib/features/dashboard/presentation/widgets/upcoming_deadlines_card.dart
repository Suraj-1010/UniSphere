import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/utils/date_time_formatter.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/core/widgets/unisphere_empty_state.dart';
import 'package:unisphere/core/widgets/unisphere_section_header.dart';
import 'package:unisphere/features/dashboard/domain/entities/dashboard_overview.dart';

/// Segmented view of upcoming assignments and upcoming examinations.
class UpcomingDeadlinesCard extends StatefulWidget {
  const UpcomingDeadlinesCard({
    required this.assignments,
    required this.examinations,
    super.key,
  });

  final List<AcademicDeadlineSummary> assignments;
  final List<AcademicDeadlineSummary> examinations;

  @override
  State<UpcomingDeadlinesCard> createState() => _UpcomingDeadlinesCardState();
}

class _UpcomingDeadlinesCardState extends State<UpcomingDeadlinesCard> {
  bool _showExams = false;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final List<AcademicDeadlineSummary> activeItems =
        _showExams ? widget.examinations : widget.assignments;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        UniSphereSectionHeader(
          title: 'Upcoming Deadlines',
          subtitle: 'Stay ahead of coursework and exam dates',
          actionLabel: _showExams ? 'Exam Center' : 'Assignments',
          onAction: () => context.push(
            _showExams ? AppRoutes.examinations : AppRoutes.academic,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        UniSphereCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              SegmentedButton<bool>(
                segments: <ButtonSegment<bool>>[
                  ButtonSegment<bool>(
                    value: false,
                    icon: const Icon(Icons.assignment_outlined, size: 18),
                    label: Text('Assignments (${widget.assignments.length})'),
                  ),
                  ButtonSegment<bool>(
                    value: true,
                    icon: const Icon(Icons.quiz_outlined, size: 18),
                    label: Text('Exams (${widget.examinations.length})'),
                  ),
                ],
                selected: <bool>{_showExams},
                onSelectionChanged: (Set<bool> selection) {
                  setState(() {
                    _showExams = selection.first;
                  });
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              if (activeItems.isEmpty)
                UniSphereEmptyState(
                  icon: _showExams
                      ? Icons.event_note_rounded
                      : Icons.task_alt_rounded,
                  title: _showExams
                      ? 'No upcoming examinations'
                      : 'No pending assignments',
                  description: _showExams
                      ? 'Exam dates and countdowns will appear here once scheduled.'
                      : 'Create assignments with deadlines in Academic Management to track them here.',
                  compact: true,
                )
              else
                ...activeItems.map((AcademicDeadlineSummary item) {
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      item.isExam
                          ? Icons.school_outlined
                          : Icons.description_outlined,
                      color: scheme.primary,
                    ),
                    title: Text(item.title, style: textTheme.titleSmall),
                    subtitle: Text(item.courseName, style: textTheme.bodySmall),
                    trailing: Text(
                      DateTimeFormatter.formatShortDateTime(item.dueDate),
                      style: textTheme.labelMedium,
                    ),
                  );
                }),
            ],
          ),
        ),
      ],
    );
  }
}
