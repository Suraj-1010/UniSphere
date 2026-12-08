import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/utils/responsive_layout.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/features/study/domain/entities/study_entities.dart';
import 'package:unisphere/features/study/presentation/providers/study_providers.dart';
import 'package:unisphere/shared/widgets/status_badge.dart';

/// Interactive flip-card practice screen for a custom flashcard deck.
class FlashcardStudyScreen extends ConsumerStatefulWidget {
  const FlashcardStudyScreen({
    required this.deckName,
    super.key,
  });

  final String deckName;

  @override
  ConsumerState<FlashcardStudyScreen> createState() =>
      _FlashcardStudyScreenState();
}

class _FlashcardStudyScreenState extends ConsumerState<FlashcardStudyScreen> {
  int _currentIndex = 0;
  bool _showingBack = false;
  bool _deckCompleted = false;

  void _rateAndAdvance(
    List<FlashcardEntity> deckCards,
    FlashcardEntity currentCard,
    int masteryLevel,
  ) {
    ref.read(flashcardsProvider.notifier).updateMastery(
          currentCard,
          masteryLevel,
        );
    setState(() {
      _showingBack = false;
      if (_currentIndex + 1 >= deckCards.length) {
        _deckCompleted = true;
      } else {
        _currentIndex += 1;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final List<FlashcardEntity> deckCards =
        (ref.watch(flashcardsProvider).value ?? const <FlashcardEntity>[])
            .where((FlashcardEntity c) => c.deckName == widget.deckName)
            .toList();
    final TextTheme textTheme = Theme.of(context).textTheme;

    if (deckCards.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.deckName)),
        body: Center(
          child: Text('No cards found in "${widget.deckName}".'),
        ),
      );
    }

    if (_deckCompleted) {
      final int masteredCount = deckCards
          .where((FlashcardEntity c) => c.isMastered)
          .length;
      return Scaffold(
        appBar: AppBar(title: Text(widget.deckName)),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: UniSphereCard(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(
                        Icons.emoji_events_outlined,
                        size: 52,
                        color: AppColors.success,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text('Deck Review Complete!', style: textTheme.headlineSmall),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Mastered $masteredCount of ${deckCards.length} cards in "${widget.deckName}".',
                        textAlign: TextAlign.center,
                        style: textTheme.bodyMedium,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      UniSphereButton(
                        label: 'Restart Deck',
                        icon: Icons.replay_rounded,
                        expand: true,
                        onPressed: () {
                          setState(() {
                            _currentIndex = 0;
                            _showingBack = false;
                            _deckCompleted = false;
                          });
                        },
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      UniSphereButton(
                        label: 'Done',
                        variant: UniSphereButtonVariant.outlined,
                        expand: true,
                        onPressed: () => context.pop(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final int safeIndex = _currentIndex.clamp(0, deckCards.length - 1);
    final FlashcardEntity activeCard = deckCards[safeIndex];

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.deckName),
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Padding(
              padding: ResponsiveLayout.horizontalPagePadding(context).add(
                const EdgeInsets.symmetric(vertical: AppSpacing.md),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        'Card ${safeIndex + 1} of ${deckCards.length}',
                        style: textTheme.titleSmall,
                      ),
                      StatusBadge(
                        label: _showingBack ? 'Answer (Back)' : 'Prompt (Front)',
                        color: _showingBack
                            ? AppColors.success
                            : AppColors.primaryIndigo,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  LinearProgressIndicator(
                    value: (safeIndex + 1) / deckCards.length,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Expanded(
                    child: UniSphereCard(
                      onTap: () => setState(() => _showingBack = !_showingBack),
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      child: Center(
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(
                                _showingBack
                                    ? activeCard.backText
                                    : activeCard.frontText,
                                textAlign: TextAlign.center,
                                style: textTheme.headlineSmall,
                              ),
                              const SizedBox(height: AppSpacing.lg),
                              Text(
                                'Tap card to flip',
                                style: textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  if (!_showingBack)
                    UniSphereButton(
                      label: 'Reveal Answer',
                      icon: Icons.flip_rounded,
                      expand: true,
                      onPressed: () => setState(() => _showingBack = true),
                    )
                  else
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: UniSphereButton(
                            label: 'Needs Review',
                            icon: Icons.refresh_rounded,
                            variant: UniSphereButtonVariant.outlined,
                            onPressed: () =>
                                _rateAndAdvance(deckCards, activeCard, 1),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: UniSphereButton(
                            label: 'Mastered',
                            icon: Icons.check_rounded,
                            onPressed: () =>
                                _rateAndAdvance(deckCards, activeCard, 2),
                          ),
                        ),
                      ],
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
