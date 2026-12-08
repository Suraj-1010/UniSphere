import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/utils/validators.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/core/widgets/unisphere_dialog.dart';
import 'package:unisphere/core/widgets/unisphere_empty_state.dart';
import 'package:unisphere/core/widgets/unisphere_text_field.dart';
import 'package:unisphere/features/study/domain/entities/study_entities.dart';
import 'package:unisphere/features/study/presentation/providers/study_providers.dart';
import 'package:unisphere/shared/widgets/status_badge.dart';
import 'package:uuid/uuid.dart';

/// Custom flashcard decks browser and card creator inside Study Hub.
class FlashcardsTabView extends ConsumerWidget {
  const FlashcardsTabView({
    required this.flashcards,
    super.key,
  });

  final List<FlashcardEntity> flashcards;

  static Future<void> showAddCardSheet(
    BuildContext context,
    WidgetRef ref, {
    String? initialDeckName,
  }) async {
    const Uuid uuid = Uuid();
    final GlobalKey<FormState> formKey = GlobalKey<FormState>();
    final TextEditingController deckCtrl = TextEditingController(
      text: initialDeckName ?? '',
    );
    final TextEditingController frontCtrl = TextEditingController();
    final TextEditingController backCtrl = TextEditingController();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (BuildContext sheetCtx) {
        final double inset = MediaQuery.viewInsetsOf(sheetCtx).bottom;
        return SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.xl + inset,
            ),
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    'Add Flashcard',
                    style: Theme.of(sheetCtx).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  UniSphereTextField(
                    label: 'Deck Name',
                    controller: deckCtrl,
                    hintText: 'Operating Systems Midterm',
                    prefixIcon: Icons.style_outlined,
                    validator: (String? v) => Validators.requiredText(
                      v,
                      fieldName: 'Deck name',
                      minLength: 1,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  UniSphereTextField(
                    label: 'Front (Prompt / Question)',
                    controller: frontCtrl,
                    hintText: 'What is a deadlock?',
                    maxLines: 2,
                    validator: (String? v) => Validators.requiredText(
                      v,
                      fieldName: 'Front text',
                      minLength: 1,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  UniSphereTextField(
                    label: 'Back (Answer / Definition)',
                    controller: backCtrl,
                    hintText:
                        'A state where processes block waiting on resources held by each other.',
                    maxLines: 3,
                    validator: (String? v) => Validators.requiredText(
                      v,
                      fieldName: 'Back text',
                      minLength: 1,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  UniSphereButton(
                    label: 'Save Flashcard',
                    icon: Icons.check_rounded,
                    expand: true,
                    onPressed: () async {
                      if (!(formKey.currentState?.validate() ?? false)) {
                        return;
                      }
                      final String userId = ref
                          .read(studyRepositoryProvider)
                          .activeUserId;
                      await ref.read(flashcardsProvider.notifier).saveFlashcard(
                            FlashcardEntity(
                              id: uuid.v4(),
                              userId: userId,
                              deckName: deckCtrl.text.trim(),
                              frontText: frontCtrl.text.trim(),
                              backText: backCtrl.text.trim(),
                            ),
                          );
                      if (sheetCtx.mounted) {
                        Navigator.of(sheetCtx).pop();
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    if (flashcards.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: UniSphereEmptyState(
            icon: Icons.style_outlined,
            title: 'No flashcard decks yet',
            description:
                'Build custom flashcard decks for definitions, theorems, vocabulary, and active recall practice.',
            actionLabel: 'Create First Flashcard',
            onAction: () => showAddCardSheet(context, ref),
          ),
        ),
      );
    }

    final Map<String, List<FlashcardEntity>> decks =
        <String, List<FlashcardEntity>>{};
    for (final FlashcardEntity card in flashcards) {
      decks.putIfAbsent(card.deckName, () => <FlashcardEntity>[]).add(card);
    }
    final List<String> deckNames = decks.keys.toList()..sort();

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        96,
      ),
      itemCount: deckNames.length,
      itemBuilder: (BuildContext context, int index) {
        final String deckName = deckNames[index];
        final List<FlashcardEntity> cards = decks[deckName]!;
        final int mastered = cards.where((FlashcardEntity c) => c.isMastered).length;
        final double masteryRatio = cards.isNotEmpty
            ? mastered / cards.length
            : 0.0;

        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: UniSphereCard(
            onTap: () {
              final String encoded = Uri.encodeComponent(deckName);
              context.push('${AppRoutes.flashcardStudy}?deck=$encoded');
            },
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(deckName, style: textTheme.titleMedium),
                          const SizedBox(height: 2),
                          Text(
                            '${cards.length} ${cards.length == 1 ? 'card' : 'cards'} • $mastered mastered',
                            style: textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Add card to deck',
                      onPressed: () => showAddCardSheet(
                        context,
                        ref,
                        initialDeckName: deckName,
                      ),
                      icon: const Icon(Icons.add_circle_outline_rounded),
                    ),
                    IconButton(
                      tooltip: 'Delete deck',
                      onPressed: () async {
                        final bool? ok = await UniSphereDialog.show(
                          context,
                          title: 'Delete "$deckName"?',
                          message:
                              'Deletes all ${cards.length} flashcards in this deck.',
                          confirmLabel: 'Delete Deck',
                          isDestructive: true,
                        );
                        if (ok == true) {
                          await ref
                              .read(flashcardsProvider.notifier)
                              .deleteDeck(deckName);
                        }
                      },
                      icon: const Icon(Icons.delete_outline_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: masteryRatio,
                    minHeight: 7,
                    backgroundColor: scheme.surfaceContainerHighest,
                    color: AppColors.success,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                const StatusBadge(
                  label: 'Tap to Study Deck',
                  color: AppColors.primaryIndigo,
                  icon: Icons.play_arrow_rounded,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
