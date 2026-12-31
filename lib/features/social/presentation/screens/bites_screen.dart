import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:unisphere/app/frame/app_frame.dart';
import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/app/theme/app_typography.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/utils/ui_feedback.dart';
import 'package:unisphere/core/utils/validators.dart';
import 'package:unisphere/core/widgets/adaptive_sheet.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/core/widgets/unisphere_empty_state.dart';
import 'package:unisphere/core/widgets/unisphere_text_field.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';
import 'package:unisphere/features/share/share_sheet.dart';
import 'package:unisphere/features/social/data/sample_campus.dart';
import 'package:unisphere/features/social/domain/social_entities.dart';
import 'package:unisphere/features/social/presentation/providers/social_providers.dart';
import 'package:unisphere/features/social/presentation/widgets/ink_picker.dart';
import 'package:unisphere/features/social/presentation/widgets/sample_campus_controls.dart';
import 'package:unisphere/features/study/domain/entities/study_entities.dart';
import 'package:unisphere/features/study/presentation/providers/study_providers.dart';
import 'package:unisphere/shared/models/social_models.dart';
import 'package:unisphere/shared/widgets/moderation_sheets.dart';
import 'package:unisphere/shared/widgets/person_avatar.dart';
import 'package:uuid/uuid.dart';

/// Bites: one idea per swipe. Read the hook, guess, tap to see the answer.
class BitesScreen extends ConsumerStatefulWidget {
  const BitesScreen({super.key});

  @override
  ConsumerState<BitesScreen> createState() => _BitesScreenState();
}

class _BitesScreenState extends ConsumerState<BitesScreen> {
  final PageController _pages = PageController();

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _turn(int by) {
    if (!_pages.hasClients) {
      return;
    }
    final int target = (_pages.page ?? 0).round() + by;
    if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(target);
      return;
    }
    _pages
        .animateToPage(
          target,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
        )
        .ignore();
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<BiteEntity>> value = ref.watch(bitesProvider);
    final List<BiteEntity> bites = value.value ?? const <BiteEntity>[];
    final bool hasSideNav = AppFrameScope.hasSideNavigationOf(context);

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.arrowDown): () => _turn(1),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () => _turn(-1),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          appBar: AppBar(
            leading: appBarFallbackLeading(context, AppRoutes.community),
            title: const Text('Bites'),
            actions: <Widget>[
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: TextButton.icon(
                  onPressed: () => showBiteComposer(context),
                  icon: const Icon(Icons.add_rounded, size: 20),
                  label: const Text('New bite'),
                ),
              ),
            ],
          ),
          body: SafeArea(
            child: bites.isEmpty
                ? Center(
                    child: value.isLoading
                        ? const CircularProgressIndicator()
                        : SingleChildScrollView(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                UniSphereEmptyState(
                                  icon: Icons.bolt_rounded,
                                  title: 'Teach one thing in ten seconds',
                                  description:
                                      'A bite is a question and a short answer. Swipe through them between classes.',
                                  actionLabel: 'Make the first bite',
                                  onAction: () => showBiteComposer(context),
                                ),
                                const LoadSampleCampusButton(),
                              ],
                            ),
                          ),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Flexible(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 480),
                          child: PageView.builder(
                            controller: _pages,
                            scrollDirection: Axis.vertical,
                            itemCount: bites.length,
                            itemBuilder: (_, int i) => _BiteCard(
                              bites[i],
                              key: ValueKey<String>(bites[i].id),
                            ),
                          ),
                        ),
                      ),
                      if (hasSideNav)
                        Padding(
                          padding: const EdgeInsets.only(left: 12, right: 16),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              IconButton.outlined(
                                tooltip: 'Previous bite',
                                onPressed: () => _turn(-1),
                                icon: const Icon(Icons.arrow_upward_rounded),
                              ),
                              const SizedBox(height: 12),
                              IconButton.outlined(
                                tooltip: 'Next bite',
                                onPressed: () => _turn(1),
                                icon: const Icon(Icons.arrow_downward_rounded),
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

class _BiteCard extends ConsumerStatefulWidget {
  const _BiteCard(this.bite, {super.key});

  final BiteEntity bite;

  @override
  ConsumerState<_BiteCard> createState() => _BiteCardState();
}

class _BiteCardState extends ConsumerState<_BiteCard> {
  bool _revealed = false;

  static const String _deck = 'Saved bites';

  Future<void> _saveCard(bool alreadySaved) async {
    if (alreadySaved) {
      showMessage(context, 'Already in your "$_deck" flashcards');
      return;
    }
    await guardUi(
      context,
      () => ref.read(flashcardsProvider.notifier).saveFlashcard(
            FlashcardEntity(
              id: const Uuid().v4(),
              userId: ref.read(communityRepositoryProvider).activeUserId,
              deckName: _deck,
              frontText: widget.bite.hook,
              backText: widget.bite.reveal,
            ),
          ),
      success: 'Added to your "$_deck" flashcards',
    );
  }

  @override
  Widget build(BuildContext context) {
    final BiteEntity bite = widget.bite;
    final String me = ref.watch(communityRepositoryProvider).activeUserId;
    final bool liked = bite.isLikedBy(me);
    final bool savedAsCard =
        (ref.watch(flashcardsProvider).value ?? const <FlashcardEntity>[]).any(
          (FlashcardEntity c) => c.deckName == _deck && c.frontText == bite.hook,
        );
    final bool short = MediaQuery.sizeOf(context).height < 560;

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Material(
        borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            gradient: AppColors.storyGradient(bite.ink),
          ),
          child: InkWell(
            onTap: () => setState(() => _revealed = !_revealed),
            child: Stack(
              children: <Widget>[
                Positioned.fill(
                  right: 68,
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(24, 24, 8, 96),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            bite.subject,
                            style: const TextStyle(
                              color: Color(0xE6FFFFFF),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            bite.hook,
                            style: TextStyle(
                              fontFamily: AppTypography.displayFamily,
                              fontSize: short ? 22 : 30,
                              height: 1.2,
                              letterSpacing: -0.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 22),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            child: _revealed
                                ? Container(
                                    key: const ValueKey<bool>(true),
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      color: AppColors.marker,
                                      borderRadius: BorderRadius.circular(
                                        AppSpacing.radiusMd,
                                      ),
                                    ),
                                    child: Text(
                                      bite.reveal,
                                      style: const TextStyle(
                                        fontSize: 16.5,
                                        height: 1.45,
                                        fontWeight: FontWeight.w500,
                                        color: AppColors.onMarker,
                                      ),
                                    ),
                                  )
                                : const Text(
                                    'Take a guess, then tap for the answer',
                                    key: ValueKey<bool>(false),
                                    style: TextStyle(
                                      fontSize: 15,
                                      color: Color(0xD9FFFFFF),
                                    ),
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 20,
                  right: 72,
                  bottom: 18,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () =>
                        context.push(AppRoutes.personPath(bite.authorId)),
                    child: Row(
                      children: <Widget>[
                        PersonAvatar(
                          userId: bite.authorId,
                          name: bite.authorName,
                          radius: 16,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            SampleCampus.isSample(bite.id)
                                ? '${bite.authorName} · Sample'
                                : bite.authorName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  right: 8,
                  bottom: 12,
                  child: Column(
                    children: <Widget>[
                      _BiteAction(
                        icon: liked
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        label: 'Like',
                        count: bite.likedBy.length,
                        onTap: () => guardUi(
                          context,
                          () => ref
                              .read(bitesProvider.notifier)
                              .toggleLike(bite.id),
                        ),
                      ),
                      _BiteAction(
                        icon: savedAsCard
                            ? Icons.library_add_check_rounded
                            : Icons.library_add_outlined,
                        label: 'Save as flashcard',
                        onTap: () => _saveCard(savedAsCard),
                      ),
                      _BiteAction(
                        icon: Icons.send_outlined,
                        label: 'Share bite',
                        onTap: () => showShareSheet(
                          context,
                          ShareContent(
                            title: bite.hook,
                            text:
                                '${bite.hook}\n\n${bite.reveal}\n\n${bite.authorName} on UniSphere',
                            route: AppRoutes.bites,
                          ),
                        ),
                      ),
                      _BiteAction(
                        icon: bite.authorId == me
                            ? Icons.delete_outline_rounded
                            : Icons.flag_outlined,
                        label: bite.authorId == me
                            ? 'Delete bite'
                            : 'Report bite',
                        onTap: () => bite.authorId == me
                            ? guardUi(
                                context,
                                () => ref
                                    .read(bitesProvider.notifier)
                                    .remove(bite.id),
                                success: 'Bite deleted',
                              )
                            : ModerationSheets.showReportSheet(
                                context,
                                ref,
                                targetType: ReportTargetType.bite,
                                targetId: bite.id,
                                targetLabel: bite.hook,
                              ),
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

class _BiteAction extends StatelessWidget {
  const _BiteAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.count = 0,
  });

  final IconData icon;
  final String label;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        IconButton(
          tooltip: label,
          iconSize: 27,
          color: Colors.white,
          onPressed: onTap,
          icon: Icon(icon),
        ),
        if (count > 0)
          Text(
            '$count',
            style: const TextStyle(
              fontSize: 13,
              height: 1,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
      ],
    );
  }
}

Future<void> showBiteComposer(BuildContext context) =>
    showAdaptiveSheet<void>(context, builder: (_) => const _BiteComposer());

class _BiteComposer extends ConsumerStatefulWidget {
  const _BiteComposer();

  @override
  ConsumerState<_BiteComposer> createState() => _BiteComposerState();
}

class _BiteComposerState extends ConsumerState<_BiteComposer> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _subject = TextEditingController();
  final TextEditingController _hook = TextEditingController();
  final TextEditingController _reveal = TextEditingController();
  int _ink = 0;
  bool _busy = false;

  @override
  void dispose() {
    _subject.dispose();
    _hook.dispose();
    _reveal.dispose();
    super.dispose();
  }

  Future<void> _publish() async {
    if (!(_form.currentState?.validate() ?? false)) {
      return;
    }
    setState(() => _busy = true);
    final bool done = await guardUi(
      context,
      () => ref.read(bitesProvider.notifier).add(
            subject: _subject.text,
            hook: _hook.text,
            reveal: _reveal.text,
            ink: _ink,
          ),
      success: 'Bite published',
    );
    if (!mounted) {
      return;
    }
    if (done) {
      Navigator.of(context).pop();
    } else {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _form,
      child: SheetBody(
        title: 'New bite',
        description: 'One question, one short answer.',
        children: <Widget>[
          UniSphereTextField(
            label: 'Subject',
            controller: _subject,
            hintText: 'Biology',
            validator: (String? v) => Validators.requiredText(
              v,
              fieldName: 'Subject',
              minLength: 2,
              maxLength: 60,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          UniSphereTextField(
            label: 'Question',
            controller: _hook,
            hintText: 'Why do your fingers wrinkle in water?',
            maxLines: 2,
            validator: (String? v) => Validators.requiredText(
              v,
              fieldName: 'Question',
              minLength: 3,
              maxLength: 160,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          UniSphereTextField(
            label: 'Answer',
            controller: _reveal,
            hintText: 'Your nerves narrow the blood vessels for better grip.',
            maxLines: 4,
            validator: (String? v) => Validators.requiredText(
              v,
              fieldName: 'Answer',
              minLength: 3,
              maxLength: 600,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          InkPicker(
            value: _ink,
            onChanged: (int i) => setState(() => _ink = i),
          ),
          const SizedBox(height: AppSpacing.md),
          UniSphereButton(
            label: 'Publish bite',
            expand: true,
            isLoading: _busy,
            onPressed: _publish,
          ),
        ],
      ),
    );
  }
}
