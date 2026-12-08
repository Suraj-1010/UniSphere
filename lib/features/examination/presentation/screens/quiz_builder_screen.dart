import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/errors/app_exception.dart';
import 'package:unisphere/core/utils/responsive_layout.dart';
import 'package:unisphere/core/utils/validators.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/core/widgets/unisphere_text_field.dart';
import 'package:unisphere/features/academic/domain/entities/course_entity.dart';
import 'package:unisphere/features/academic/presentation/providers/academic_providers.dart';
import 'package:unisphere/features/examination/domain/entities/exam_entities.dart';
import 'package:unisphere/features/examination/presentation/providers/examination_providers.dart';
import 'package:uuid/uuid.dart';

class _DraftQuestionControllers {
  _DraftQuestionControllers()
    : questionCtrl = TextEditingController(),
      explanationCtrl = TextEditingController(),
      optionCtrls = List<TextEditingController>.generate(
        4,
        (_) => TextEditingController(),
      );

  final TextEditingController questionCtrl;
  final TextEditingController explanationCtrl;
  final List<TextEditingController> optionCtrls;
  int correctIndex = 0;

  void dispose() {
    questionCtrl.dispose();
    explanationCtrl.dispose();
    for (final TextEditingController c in optionCtrls) {
      c.dispose();
    }
  }
}

/// Custom Quiz & Timed Examination builder screen.
class QuizBuilderScreen extends ConsumerStatefulWidget {
  const QuizBuilderScreen({super.key});

  @override
  ConsumerState<QuizBuilderScreen> createState() => _QuizBuilderScreenState();
}

class _QuizBuilderScreenState extends ConsumerState<QuizBuilderScreen> {
  static const Uuid _uuid = Uuid();
  static const List<int?> _timeLimitPresets = <int?>[null, 10, 15, 30, 60];

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _courseNameController = TextEditingController(
    text: 'General',
  );
  final TextEditingController _descriptionController = TextEditingController();
  final List<_DraftQuestionControllers> _questions =
      <_DraftQuestionControllers>[_DraftQuestionControllers()];

  String? _selectedCourseId;
  int? _timeLimitMinutes;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void dispose() {
    _titleController.dispose();
    _courseNameController.dispose();
    _descriptionController.dispose();
    for (final _DraftQuestionControllers q in _questions) {
      q.dispose();
    }
    super.dispose();
  }

  Future<void> _saveQuiz() async {
    setState(() => _errorMessage = null);
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    setState(() => _isSaving = true);
    try {
      final String quizId = _uuid.v4();
      final String userId = ref
          .read(examinationRepositoryProvider)
          .activeUserId;

      final List<QuizQuestionEntity> builtQuestions = <QuizQuestionEntity>[];
      for (int i = 0; i < _questions.length; i++) {
        final _DraftQuestionControllers draft = _questions[i];
        builtQuestions.add(
          QuizQuestionEntity(
            id: _uuid.v4(),
            quizId: quizId,
            userId: userId,
            sortOrder: i,
            questionText: draft.questionCtrl.text.trim(),
            options: draft.optionCtrls
                .map((TextEditingController c) => c.text.trim())
                .toList(),
            correctOptionIndex: draft.correctIndex,
            explanation: draft.explanationCtrl.text.trim(),
          ),
        );
      }

      final QuizEntity quiz = QuizEntity(
        id: quizId,
        userId: userId,
        courseId: _selectedCourseId,
        courseName: _courseNameController.text.trim(),
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        timeLimitMinutes: _timeLimitMinutes,
        questions: builtQuestions,
        createdAt: DateTime.now(),
      );

      await ref.read(quizzesProvider.notifier).saveQuiz(quiz);
      if (mounted) {
        context.pop();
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
    final List<CourseEntity> courses =
        ref.watch(coursesProvider).value ?? const <CourseEntity>[];
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Create Quiz / Practice Exam')),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Form(
              key: _formKey,
              child: ListView(
                padding: ResponsiveLayout.horizontalPagePadding(context).add(
                  const EdgeInsets.only(
                    top: AppSpacing.md,
                    bottom: AppSpacing.xxl,
                  ),
                ),
                children: <Widget>[
                  if (_errorMessage != null) ...<Widget>[
                    Text(
                      _errorMessage!,
                      style: textTheme.bodySmall?.copyWith(color: scheme.error),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  UniSphereCard(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Text('Quiz Details', style: textTheme.titleLarge),
                        const SizedBox(height: AppSpacing.md),
                        UniSphereTextField(
                          label: 'Quiz Title',
                          controller: _titleController,
                          hintText: 'Data Structures Practice Test 1',
                          validator: (String? v) =>
                              Validators.requiredText(v, fieldName: 'Title'),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        if (courses.isNotEmpty) ...<Widget>[
                          Text('Link Course (Optional)', style: textTheme.titleSmall),
                          const SizedBox(height: AppSpacing.xs),
                          DropdownButtonFormField<String?>(
                            isExpanded: true,
                            initialValue: _selectedCourseId,
                            items: <DropdownMenuItem<String?>>[
                              const DropdownMenuItem<String?>(
                                value: null,
                                child: Text('Custom Subject'),
                              ),
                              ...courses.map((CourseEntity c) {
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
                                  final CourseEntity c = courses.firstWhere(
                                    (CourseEntity e) => e.id == id,
                                  );
                                  _courseNameController.text = c.name;
                                }
                              });
                            },
                          ),
                          const SizedBox(height: AppSpacing.md),
                        ],
                        UniSphereTextField(
                          label: 'Course / Subject Name',
                          controller: _courseNameController,
                          validator: (String? v) => Validators.requiredText(
                            v,
                            fieldName: 'Subject',
                            minLength: 1,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text('Time Mode', style: textTheme.titleSmall),
                        const SizedBox(height: AppSpacing.xs),
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          children: _timeLimitPresets.map((int? minutes) {
                            return ChoiceChip(
                              label: Text(
                                minutes == null
                                    ? 'Untimed Practice'
                                    : 'Timed ($minutes min)',
                              ),
                              selected: _timeLimitMinutes == minutes,
                              onSelected: (_) =>
                                  setState(() => _timeLimitMinutes = minutes),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  ...List<Widget>.generate(_questions.length, (int qIdx) {
                    final _DraftQuestionControllers q = _questions[qIdx];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: UniSphereCard(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    'Question ${qIdx + 1}',
                                    style: textTheme.titleMedium,
                                  ),
                                ),
                                if (_questions.length > 1)
                                  IconButton(
                                    tooltip: 'Remove question',
                                    onPressed: () {
                                      setState(() {
                                        final _DraftQuestionControllers removed =
                                            _questions.removeAt(qIdx);
                                        removed.dispose();
                                      });
                                    },
                                    icon: const Icon(
                                      Icons.delete_outline_rounded,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            UniSphereTextField(
                              label: 'Question Prompt',
                              controller: q.questionCtrl,
                              hintText:
                                  'What is the worst-case time complexity of binary search?',
                              maxLines: 2,
                              validator: (String? v) => Validators.requiredText(
                                v,
                                fieldName: 'Question text',
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              'Answer Options (Tap circle to mark Correct)',
                              style: textTheme.titleSmall,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            ...List<Widget>.generate(4, (int optIdx) {
                              final String letter = String.fromCharCode(
                                65 + optIdx,
                              );
                              final bool isCorrect = q.correctIndex == optIdx;
                              return Padding(
                                padding: const EdgeInsets.only(
                                  bottom: AppSpacing.xs,
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: <Widget>[
                                    IconButton(
                                      tooltip: 'Mark Option $letter as correct',
                                      onPressed: () => setState(
                                        () => q.correctIndex = optIdx,
                                      ),
                                      icon: Icon(
                                        isCorrect
                                            ? Icons.radio_button_checked_rounded
                                            : Icons.radio_button_off_rounded,
                                        color: isCorrect
                                            ? scheme.primary
                                            : scheme.onSurfaceVariant,
                                      ),
                                    ),
                                    Expanded(
                                      child: TextFormField(
                                        controller: q.optionCtrls[optIdx],
                                        decoration: InputDecoration(
                                          hintText: 'Option $letter',
                                        ),
                                        validator: (String? v) =>
                                            Validators.requiredText(
                                              v,
                                              fieldName: 'Option $letter',
                                              minLength: 1,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                            const SizedBox(height: AppSpacing.xs),
                            UniSphereTextField(
                              label: 'Correct-Answer Explanation',
                              controller: q.explanationCtrl,
                              hintText:
                                  'Explain why the correct answer holds so you can review mistakes.',
                              maxLines: 2,
                              validator: (String? v) => Validators.requiredText(
                                v,
                                fieldName: 'Explanation',
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                  UniSphereButton(
                    label: 'Add Another Question',
                    icon: Icons.add_rounded,
                    variant: UniSphereButtonVariant.secondary,
                    onPressed: () {
                      setState(() {
                        _questions.add(_DraftQuestionControllers());
                      });
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  UniSphereButton(
                    label: 'Publish Quiz',
                    icon: Icons.check_rounded,
                    isLoading: _isSaving,
                    expand: true,
                    onPressed: _saveQuiz,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
