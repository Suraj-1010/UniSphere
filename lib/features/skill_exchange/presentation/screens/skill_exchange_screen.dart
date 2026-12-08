import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/utils/date_time_formatter.dart';
import 'package:unisphere/core/utils/responsive_layout.dart';
import 'package:unisphere/core/utils/validators.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/core/widgets/unisphere_empty_state.dart';
import 'package:unisphere/core/widgets/unisphere_text_field.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';
import 'package:unisphere/features/skill_exchange/domain/entities/skill_entities.dart';
import 'package:unisphere/features/skill_exchange/domain/skill_exchange_repository.dart';
import 'package:unisphere/features/skill_exchange/presentation/providers/skill_exchange_providers.dart';
import 'package:unisphere/shared/models/social_models.dart';
import 'package:unisphere/shared/widgets/moderation_sheets.dart';
import 'package:unisphere/shared/widgets/status_badge.dart';
import 'package:uuid/uuid.dart';

/// Module 6: Student Skill Exchange screen featuring Reciprocal Skill Matching,
/// Learning Requests & Session Scheduling, Ratings, Messaging, and My Skill
/// Profile editor.
class SkillExchangeScreen extends ConsumerStatefulWidget {
  const SkillExchangeScreen({super.key});

  @override
  ConsumerState<SkillExchangeScreen> createState() =>
      _SkillExchangeScreenState();
}

class _SkillExchangeScreenState extends ConsumerState<SkillExchangeScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  bool _reciprocalOnly = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final List<SkillMatchCandidate> candidates = ref.watch(
      rankedSkillMatchesProvider,
    );
    final List<SkillRequestEntity> requests =
        ref.watch(skillRequestsProvider).value ?? const <SkillRequestEntity>[];
    final SkillProfileEntity? myProfile = ref.watch(mySkillProfileProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Skill Exchange'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Messages',
            onPressed: () => context.push(AppRoutes.messages),
            icon: const Icon(Icons.chat_bubble_outline_rounded),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: <Tab>[
            const Tab(icon: Icon(Icons.compare_arrows_rounded), text: 'Matches'),
            Tab(
              icon: const Icon(Icons.event_available_outlined),
              text: 'Sessions (${requests.length})',
            ),
            const Tab(
              icon: Icon(Icons.person_pin_outlined),
              text: 'My Skills',
            ),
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
            child: TabBarView(
              controller: _tabController,
              children: <Widget>[
                _MatchesDirectoryTab(
                  candidates: candidates,
                  myProfile: myProfile,
                  searchController: _searchController,
                  reciprocalOnly: _reciprocalOnly,
                  onToggleReciprocal: (bool v) =>
                      setState(() => _reciprocalOnly = v),
                  onQueryChanged: () => setState(() {}),
                  onSetupSkillsTap: () => _tabController.animateTo(2),
                ),
                _SkillSessionsTab(requests: requests),
                _MySkillProfileTab(existingProfile: myProfile),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MatchesDirectoryTab extends ConsumerWidget {
  const _MatchesDirectoryTab({
    required this.candidates,
    required this.myProfile,
    required this.searchController,
    required this.reciprocalOnly,
    required this.onToggleReciprocal,
    required this.onQueryChanged,
    required this.onSetupSkillsTap,
  });

  final List<SkillMatchCandidate> candidates;
  final SkillProfileEntity? myProfile;
  final TextEditingController searchController;
  final bool reciprocalOnly;
  final ValueChanged<bool> onToggleReciprocal;
  final VoidCallback onQueryChanged;
  final VoidCallback onSetupSkillsTap;

  Future<void> _showSendRequestSheet(
    BuildContext context,
    WidgetRef ref,
    SkillMatchCandidate candidate,
  ) async {
    const Uuid uuid = Uuid();
    final SkillExchangeRepository repo = ref.read(
      skillExchangeRepositoryProvider,
    );
    final TextEditingController learnCtrl = TextEditingController(
      text: candidate.matchedSkillsToLearn.isNotEmpty
          ? candidate.matchedSkillsToLearn.first
          : (candidate.profile.teachSkills.isNotEmpty
                ? candidate.profile.teachSkills.first
                : ''),
    );
    final TextEditingController offerCtrl = TextEditingController(
      text: candidate.matchedSkillsToTeach.isNotEmpty
          ? candidate.matchedSkillsToTeach.first
          : ((myProfile?.teachSkills.isNotEmpty ?? false)
                ? myProfile!.teachSkills.first
                : 'Study Help'),
    );
    final TextEditingController msgCtrl = TextEditingController();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (BuildContext ctx) {
        final double inset = MediaQuery.viewInsetsOf(ctx).bottom;
        return SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.xl + inset,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  'Request Learning Swap with ${candidate.profile.studentName}',
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.md),
                UniSphereTextField(
                  label: 'Skill You Want to Learn',
                  controller: learnCtrl,
                ),
                const SizedBox(height: AppSpacing.md),
                UniSphereTextField(
                  label: 'Skill You Offer in Return',
                  controller: offerCtrl,
                ),
                const SizedBox(height: AppSpacing.md),
                UniSphereTextField(
                  label: 'Note / Proposed Topics',
                  controller: msgCtrl,
                  maxLines: 2,
                ),
                const SizedBox(height: AppSpacing.lg),
                UniSphereButton(
                  label: 'Send Learning Request',
                  icon: Icons.send_rounded,
                  expand: true,
                  onPressed: () async {
                    if (learnCtrl.text.trim().isEmpty ||
                        offerCtrl.text.trim().isEmpty) {
                      return;
                    }
                    await ref.read(skillRequestsProvider.notifier).sendRequest(
                          SkillRequestEntity(
                            id: uuid.v4(),
                            senderId: repo.activeUserId,
                            senderName: repo.activeUserName,
                            recipientId: candidate.profile.userId,
                            recipientName: candidate.profile.studentName,
                            skillToLearn: learnCtrl.text.trim(),
                            skillOffered: offerCtrl.text.trim(),
                            message: msgCtrl.text.trim(),
                            createdAt: DateTime.now(),
                          ),
                        );
                    if (ctx.mounted) {
                      Navigator.of(ctx).pop();
                    }
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final String query = searchController.text.trim().toLowerCase();

    final List<SkillMatchCandidate> filtered = candidates.where((
      SkillMatchCandidate c,
    ) {
      if (reciprocalOnly && !c.isReciprocalSwap) {
        return false;
      }
      if (query.isEmpty) {
        return true;
      }
      final bool matchesName = c.profile.studentName.toLowerCase().contains(
        query,
      );
      final bool matchesTeach = c.profile.teachSkills.any(
        (String s) => s.toLowerCase().contains(query),
      );
      final bool matchesLearn = c.profile.learnSkills.any(
        (String s) => s.toLowerCase().contains(query),
      );
      return matchesName || matchesTeach || matchesLearn;
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: <Widget>[
        if (myProfile == null) ...<Widget>[
          UniSphereCard(
            child: Row(
              children: <Widget>[
                const Icon(
                  Icons.handshake_outlined,
                  color: AppColors.primaryIndigo,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Create your Skill Profile so UniSphere can rank reciprocal peer matches for you.',
                    style: textTheme.bodySmall,
                  ),
                ),
                TextButton(
                  onPressed: onSetupSkillsTap,
                  child: const Text('Set Up'),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        TextField(
          controller: searchController,
          onChanged: (_) => onQueryChanged(),
          decoration: const InputDecoration(
            hintText: 'Search students or skills (e.g. Python, Figma)...',
            prefixIcon: Icon(Icons.search_rounded),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Align(
          alignment: Alignment.centerLeft,
          child: FilterChip(
            label: const Text('Reciprocal Skill Swaps Only'),
            selected: reciprocalOnly,
            onSelected: onToggleReciprocal,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (filtered.isEmpty)
          UniSphereCard(
            child: UniSphereEmptyState(
              icon: Icons.people_outline_rounded,
              title: candidates.isEmpty
                  ? 'No peer skill profiles listed yet'
                  : 'No students match your filter',
              description:
                  'Set up your skills in "My Skills" and connect to Supabase to discover peers across your university.',
              actionLabel: 'Edit My Skills',
              onAction: onSetupSkillsTap,
              compact: true,
            ),
          )
        else
          ...filtered.map((SkillMatchCandidate item) {
            final SkillProfileEntity peer = item.profile;
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: UniSphereCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(peer.studentName, style: textTheme.titleMedium),
                              if (peer.universityName != null)
                                Text(
                                  peer.universityName!,
                                  style: textTheme.bodySmall,
                                ),
                            ],
                          ),
                        ),
                        if (item.isReciprocalSwap)
                          const StatusBadge(
                            label: 'Reciprocal Match',
                            color: AppColors.success,
                            icon: Icons.swap_horiz_rounded,
                          ),
                        PopupMenuButton<String>(
                          onSelected: (String action) async {
                            if (action == 'report') {
                              await ModerationSheets.showReportSheet(
                                context,
                                ref,
                                targetType: ReportTargetType.user,
                                targetId: peer.userId,
                                targetLabel: peer.studentName,
                              );
                            } else if (action == 'block') {
                              await ref
                                  .read(blockedUsersProvider.notifier)
                                  .blockUser(
                                    userId: peer.userId,
                                    userName: peer.studentName,
                                  );
                            }
                          },
                          itemBuilder: (_) => const <PopupMenuEntry<String>>[
                            PopupMenuItem<String>(
                              value: 'report',
                              child: Text('Report Profile'),
                            ),
                            PopupMenuItem<String>(
                              value: 'block',
                              child: Text('Block Student'),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Can Teach: ${peer.teachSkills.join(', ')}',
                      style: textTheme.bodyMedium,
                    ),
                    Text(
                      'Wants to Learn: ${peer.learnSkills.join(', ')}',
                      style: textTheme.bodySmall,
                    ),
                    if (peer.ratingCount > 0) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        '★ ${peer.ratingAverage.toStringAsFixed(1)} (${peer.ratingCount} reviews)',
                        style: textTheme.labelMedium,
                      ),
                    ],
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: <Widget>[
                        UniSphereButton(
                          label: 'Request Swap',
                          icon: Icons.handshake_outlined,
                          onPressed: () =>
                              _showSendRequestSheet(context, ref, item),
                        ),
                        UniSphereButton(
                          label: 'Message',
                          icon: Icons.chat_bubble_outline_rounded,
                          variant: UniSphereButtonVariant.outlined,
                          onPressed: () async {
                            final ConversationEntity conv = await ref
                                .read(conversationsProvider.notifier)
                                .openOrCreate(
                                  peerId: peer.userId,
                                  peerName: peer.studentName,
                                  contextType:
                                      ConversationContextType.skillExchange,
                                  contextTitle: 'Skill Exchange',
                                );
                            if (context.mounted) {
                              await context.push(
                                AppRoutes.chatThreadPath(conv.id),
                              );
                            }
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}

class _SkillSessionsTab extends ConsumerWidget {
  const _SkillSessionsTab({required this.requests});

  final List<SkillRequestEntity> requests;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String myId = ref
        .watch(skillExchangeRepositoryProvider)
        .activeUserId;
    final TextTheme textTheme = Theme.of(context).textTheme;

    if (requests.isEmpty) {
      return const Center(
        child: UniSphereEmptyState(
          icon: Icons.event_available_outlined,
          title: 'No learning requests yet',
          description:
              'Incoming and outgoing skill-swap requests, scheduled sessions, and peer ratings appear here.',
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(AppSpacing.md),
      itemCount: requests.length,
      itemBuilder: (BuildContext context, int index) {
        final SkillRequestEntity req = requests[index];
        final bool isIncoming = req.recipientId == myId;

        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: UniSphereCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        isIncoming
                            ? 'From ${req.senderName}'
                            : 'To ${req.recipientName}',
                        style: textTheme.titleMedium,
                      ),
                    ),
                    StatusBadge(
                      label: req.status.label,
                      color: switch (req.status) {
                        SkillRequestStatus.accepted => AppColors.primaryBlue,
                        SkillRequestStatus.completed => AppColors.success,
                        SkillRequestStatus.rejected => AppColors.error,
                        SkillRequestStatus.pending => AppColors.warning,
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Learn: ${req.skillToLearn} ⇄ Offer: ${req.skillOffered}',
                  style: textTheme.bodyMedium,
                ),
                if (req.scheduledAt != null)
                  Text(
                    'Scheduled: ${DateTimeFormatter.formatShortDateTime(req.scheduledAt!)}',
                    style: textTheme.labelMedium,
                  ),
                if (req.rating != null)
                  Text(
                    'Rated ★ ${req.rating}/5 ${req.reviewComment ?? ''}',
                    style: textTheme.bodySmall,
                  ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: <Widget>[
                    if (isIncoming && req.status == SkillRequestStatus.pending)
                      UniSphereButton(
                        label: 'Accept',
                        onPressed: () => ref
                            .read(skillRequestsProvider.notifier)
                            .updateRequest(
                              req.copyWith(status: SkillRequestStatus.accepted),
                            ),
                      ),
                    if (isIncoming && req.status == SkillRequestStatus.pending)
                      UniSphereButton(
                        label: 'Decline',
                        variant: UniSphereButtonVariant.outlined,
                        onPressed: () => ref
                            .read(skillRequestsProvider.notifier)
                            .updateRequest(
                              req.copyWith(status: SkillRequestStatus.rejected),
                            ),
                      ),
                    if (req.status == SkillRequestStatus.accepted)
                      UniSphereButton(
                        label: 'Schedule Session',
                        variant: UniSphereButtonVariant.secondary,
                        onPressed: () async {
                          final DateTime now = DateTime.now();
                          final DateTime? date = await showDatePicker(
                            context: context,
                            initialDate: now.add(const Duration(days: 1)),
                            firstDate: now,
                            lastDate: now.add(const Duration(days: 90)),
                          );
                          if (date != null) {
                            await ref
                                .read(skillRequestsProvider.notifier)
                                .updateRequest(
                                  req.copyWith(
                                    scheduledAt: DateTime(
                                      date.year,
                                      date.month,
                                      date.day,
                                      16,
                                      0,
                                    ),
                                  ),
                                );
                          }
                        },
                      ),
                    if (req.status == SkillRequestStatus.accepted &&
                        req.rating == null)
                      UniSphereButton(
                        label: 'Complete & Rate ★5',
                        variant: UniSphereButtonVariant.outlined,
                        onPressed: () => ref
                            .read(skillRequestsProvider.notifier)
                            .updateRequest(
                              req.copyWith(
                                status: SkillRequestStatus.completed,
                                rating: 5,
                              ),
                            ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _MySkillProfileTab extends ConsumerStatefulWidget {
  const _MySkillProfileTab({this.existingProfile});

  final SkillProfileEntity? existingProfile;

  @override
  ConsumerState<_MySkillProfileTab> createState() => _MySkillProfileTabState();
}

class _MySkillProfileTabState extends ConsumerState<_MySkillProfileTab> {
  static const Uuid _uuid = Uuid();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _teachController;
  late final TextEditingController _learnController;
  late final TextEditingController _bioController;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final SkillProfileEntity? p = widget.existingProfile;
    final String defaultName = ref
        .read(skillExchangeRepositoryProvider)
        .activeUserName;
    _nameController = TextEditingController(text: p?.studentName ?? defaultName);
    _teachController = TextEditingController(
      text: p?.teachSkills.join(', ') ?? '',
    );
    _learnController = TextEditingController(
      text: p?.learnSkills.join(', ') ?? '',
    );
    _bioController = TextEditingController(text: p?.bio ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _teachController.dispose();
    _learnController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  List<String> _splitSkills(String raw) => raw
      .split(',')
      .map((String s) => s.trim())
      .where((String s) => s.isNotEmpty)
      .toList();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: <Widget>[
        UniSphereCard(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                UniSphereTextField(
                  label: 'Display Name',
                  controller: _nameController,
                  validator: (String? v) =>
                      Validators.requiredText(v, fieldName: 'Name'),
                ),
                const SizedBox(height: AppSpacing.md),
                UniSphereTextField(
                  label: 'Skills I Can Teach (Comma-separated)',
                  controller: _teachController,
                  hintText: 'Python, Java, Calculus',
                  validator: (String? v) => Validators.requiredText(
                    v,
                    fieldName: 'Teachable skills',
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                UniSphereTextField(
                  label: 'Skills I Want to Learn (Comma-separated)',
                  controller: _learnController,
                  hintText: 'Photoshop, Video Editing, Spanish',
                  validator: (String? v) => Validators.requiredText(
                    v,
                    fieldName: 'Skills to learn',
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                UniSphereTextField(
                  label: 'Short Tutoring Bio (Optional)',
                  controller: _bioController,
                  maxLines: 3,
                ),
                const SizedBox(height: AppSpacing.lg),
                UniSphereButton(
                  label: 'Save Skill Profile',
                  icon: Icons.check_rounded,
                  isLoading: _saving,
                  expand: true,
                  onPressed: () async {
                    if (!(_formKey.currentState?.validate() ?? false)) {
                      return;
                    }
                    setState(() => _saving = true);
                    try {
                      final SkillExchangeRepository repo = ref.read(
                        skillExchangeRepositoryProvider,
                      );
                      await ref
                          .read(skillProfilesProvider.notifier)
                          .saveMySkillProfile(
                            SkillProfileEntity(
                              id: widget.existingProfile?.id ?? _uuid.v4(),
                              userId: repo.activeUserId,
                              studentName: _nameController.text.trim(),
                              teachSkills: _splitSkills(_teachController.text),
                              learnSkills: _splitSkills(_learnController.text),
                              bio: _bioController.text.trim(),
                              ratingAverage:
                                  widget.existingProfile?.ratingAverage ?? 0.0,
                              ratingCount:
                                  widget.existingProfile?.ratingCount ?? 0,
                            ),
                          );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Skill profile saved!'),
                          ),
                        );
                      }
                    } finally {
                      if (mounted) {
                        setState(() => _saving = false);
                      }
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
