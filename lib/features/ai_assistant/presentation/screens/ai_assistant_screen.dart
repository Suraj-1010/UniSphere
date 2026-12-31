import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/utils/responsive_layout.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/features/ai_assistant/domain/entities/ai_entities.dart';
import 'package:unisphere/features/ai_assistant/presentation/providers/ai_assistant_providers.dart';
import 'package:unisphere/features/examination/domain/entities/exam_entities.dart';
import 'package:unisphere/features/examination/presentation/providers/examination_providers.dart';
import 'package:unisphere/features/study/domain/entities/study_entities.dart';
import 'package:unisphere/features/study/presentation/providers/study_providers.dart';
import 'package:unisphere/shared/widgets/status_badge.dart';

/// Module 10: AI Student Assistant screen with context-aware academic queries,
/// study-plan import, one-tap quiz saving, quota indicator, and academic
/// integrity disclaimer.
class AiAssistantScreen extends ConsumerStatefulWidget {
  const AiAssistantScreen({super.key});

  @override
  ConsumerState<AiAssistantScreen> createState() => _AiAssistantScreenState();
}

class _AiAssistantScreenState extends ConsumerState<AiAssistantScreen> {
  final TextEditingController _promptController = TextEditingController();
  AiRequestMode _selectedMode = AiRequestMode.chat;
  bool _includeContext = true;

  static const List<({String label, AiRequestMode mode, String prompt})>
  _quickPrompts = <({String label, AiRequestMode mode, String prompt})>[
    (
      label: 'Assignments this week',
      mode: AiRequestMode.summary,
      prompt: 'What assignments do I have this week and how is my study progress?',
    ),
    (
      label: 'Create exam study plan',
      mode: AiRequestMode.studyPlan,
      prompt: 'Create a study plan for my upcoming assignments and examinations.',
    ),
    (
      label: 'Generate Python quiz',
      mode: AiRequestMode.quiz,
      prompt: 'Python data structures and recursion fundamentals',
    ),
    (
      label: 'Explain Big-O notation',
      mode: AiRequestMode.chat,
      prompt: 'Explain Big-O time complexity clearly with a practical example.',
    ),
  ];

  @override
  void dispose() {
    _promptController.dispose();
    super.dispose();
  }

  Future<void> _submit([String? presetPrompt, AiRequestMode? presetMode]) async {
    final String text = presetPrompt ?? _promptController.text;
    final AiRequestMode mode = presetMode ?? _selectedMode;
    if (text.trim().isEmpty) {
      return;
    }
    if (presetPrompt == null) {
      _promptController.clear();
    } else {
      setState(() => _selectedMode = mode);
    }

    await ref.read(aiConversationProvider.notifier).sendPrompt(
          prompt: text,
          mode: mode,
          includeStudentContext: _includeContext,
        );
  }

  @override
  Widget build(BuildContext context) {
    final AiConversationState chat = ref.watch(aiConversationProvider);
    final bool isCloudProxy = ref
        .watch(aiAssistantRepositoryProvider)
        .isCloudProxyAvailable;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('AI Student Assistant'),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.md),
            child: StatusBadge(
              label: '${chat.remainingQuota} left today',
              color: chat.remainingQuota > 5
                  ? AppColors.primaryIndigo
                  : AppColors.warning,
              icon: Icons.bolt_rounded,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 740),
            child: Column(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.xs,
                    AppSpacing.md,
                    0,
                  ),
                  child: UniSphereCard(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    borderColor: AppColors.info.withValues(alpha: 0.35),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            const Icon(
                              Icons.school_outlined,
                              size: 16,
                              color: AppColors.info,
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Expanded(
                              child: Text(
                                'Academic Assistance Notice: AI output is for study guidance, not guaranteed answers.',
                                style: textTheme.bodySmall,
                              ),
                            ),
                          ],
                        ),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                isCloudProxy
                                    ? 'Secured Edge Proxy Active'
                                    : 'Local Context Mode (Zero Client Keys)',
                                style: textTheme.labelMedium,
                              ),
                            ),
                            Switch(
                              value: _includeContext,
                              onChanged: (bool v) =>
                                  setState(() => _includeContext = v),
                            ),
                            Text('Use My Data', style: textTheme.bodySmall),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.xs,
                  ),
                  child: Row(
                    children: AiRequestMode.values.map((AiRequestMode m) {
                      return Padding(
                        padding: const EdgeInsets.only(right: AppSpacing.xs),
                        child: ChoiceChip(
                          label: Text(m.label),
                          selected: _selectedMode == m,
                          onSelected: (_) => setState(() => _selectedMode = m),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                Expanded(
                  child: chat.messages.isEmpty
                      ? ListView(
                          padding: ResponsiveLayout.horizontalPagePadding(
                            context,
                          ).add(
                            const EdgeInsets.symmetric(vertical: AppSpacing.md),
                          ),
                          children: <Widget>[
                            Text(
                              'Ask UniSphere AI',
                              style: textTheme.headlineSmall,
                            ),
                            const SizedBox(height: AppSpacing.xxs),
                            Text(
                              'Tap a prompt below or ask anything about your timetable, assignments, study plans, or coursework.',
                              style: textTheme.bodyMedium,
                            ),
                            const SizedBox(height: AppSpacing.md),
                            ..._quickPrompts.map(
                              (
                                ({
                                  String label,
                                  AiRequestMode mode,
                                  String prompt,
                                })
                                item,
                              ) {
                                return Padding(
                                  padding: const EdgeInsets.only(
                                    bottom: AppSpacing.xs,
                                  ),
                                  child: UniSphereCard(
                                    onTap: () => _submit(item.prompt, item.mode),
                                    child: Row(
                                      children: <Widget>[
                                        const Icon(
                                          Icons.auto_awesome_outlined,
                                          color: AppColors.primaryIndigo,
                                        ),
                                        const SizedBox(width: AppSpacing.sm),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: <Widget>[
                                              Text(
                                                item.label,
                                                style: textTheme.titleSmall,
                                              ),
                                              Text(
                                                item.prompt,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: textTheme.bodySmall,
                                              ),
                                            ],
                                          ),
                                        ),
                                        const Icon(Icons.chevron_right_rounded),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          itemCount: chat.messages.length,
                          itemBuilder: (BuildContext context, int index) {
                            final AiChatMessage msg = chat.messages[index];
                            return Padding(
                              padding: const EdgeInsets.only(
                                bottom: AppSpacing.sm,
                              ),
                              child: Align(
                                alignment: msg.isUser
                                    ? Alignment.centerRight
                                    : Alignment.centerLeft,
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 540,
                                  ),
                                  child: UniSphereCard(
                                    backgroundColor: msg.isUser
                                        ? scheme.primaryContainer
                                        : scheme.surface,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          msg.text,
                                          style: textTheme.bodyMedium?.copyWith(
                                            color: scheme.onSurface,
                                          ),
                                        ),
                                        if (msg.suggestedTasks.isNotEmpty) ...<
                                          Widget
                                        >[
                                          const SizedBox(height: AppSpacing.sm),
                                          UniSphereButton(
                                            label:
                                                'Add ${msg.suggestedTasks.length} Tasks to Study Planner',
                                            icon: Icons.playlist_add_check_rounded,
                                            variant: UniSphereButtonVariant
                                                .secondary,
                                            onPressed: () async {
                                              for (final StudyPlanTask task
                                                  in msg.suggestedTasks) {
                                                await ref
                                                    .read(
                                                      studyPlannerProvider
                                                          .notifier,
                                                    )
                                                    .addTask(
                                                      title: task.title,
                                                      subjectName:
                                                          task.subjectName,
                                                      targetMinutes:
                                                          task.targetMinutes,
                                                    );
                                              }
                                              if (context.mounted) {
                                                ScaffoldMessenger.of(
                                                  context,
                                                ).showSnackBar(
                                                  const SnackBar(
                                                    content: Text(
                                                      'Added tasks to Study Hub Planner!',
                                                    ),
                                                  ),
                                                );
                                              }
                                            },
                                          ),
                                        ],
                                        if (msg.generatedQuiz != null &&
                                            msg
                                                .generatedQuiz!
                                                .questions
                                                .isNotEmpty) ...<Widget>[
                                          const SizedBox(height: AppSpacing.sm),
                                          UniSphereButton(
                                            label:
                                                'Save "${msg.generatedQuiz!.title}" & Practice',
                                            icon: Icons.quiz_outlined,
                                            onPressed: () async {
                                              final QuizEntity saved = await ref
                                                  .read(
                                                    quizzesProvider.notifier,
                                                  )
                                                  .saveQuiz(msg.generatedQuiz!);
                                              if (context.mounted) {
                                                await context.push(
                                                  AppRoutes.quizRunnerPath(
                                                    saved.id,
                                                  ),
                                                );
                                              }
                                            },
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
                if (chat.isLoading) const LinearProgressIndicator(),
                if (chat.errorMessage != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: 4,
                    ),
                    child: Text(
                      chat.errorMessage!,
                      style: textTheme.bodySmall?.copyWith(color: scheme.error),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          controller: _promptController,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _submit(),
                          decoration: InputDecoration(
                            hintText: 'Ask ${_selectedMode.label}...',
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      IconButton.filled(
                        style: IconButton.styleFrom(
                          foregroundColor: Theme.of(context).colorScheme.onPrimary,
                        ),
                        tooltip: 'Send prompt',
                        onPressed: chat.isLoading ? null : () => _submit(),
                        icon: const Icon(Icons.send_rounded),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
