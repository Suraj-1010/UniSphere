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
import 'package:unisphere/features/community/domain/community_repository.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';
import 'package:unisphere/features/profile/domain/entities/student_profile.dart';
import 'package:unisphere/features/profile/presentation/providers/profile_providers.dart';
import 'package:unisphere/features/profile/presentation/providers/user_preferences_provider.dart';
import 'package:unisphere/shared/models/social_models.dart';
import 'package:unisphere/shared/widgets/status_badge.dart';
import 'package:uuid/uuid.dart';

enum _InboxRoleFilter {
  all('All'),
  teachers('Teachers'),
  students('Students');

  const _InboxRoleFilter(this.label);
  final String label;

  bool matches(CampusRole role) {
    return switch (this) {
      _InboxRoleFilter.all => true,
      _InboxRoleFilter.teachers => role.isTeacher,
      _InboxRoleFilter.students => role.isStudent,
    };
  }
}

/// Compact pill badge explicitly labeling a user as `Student` or `Teacher`.
class CampusRoleBadge extends StatelessWidget {
  const CampusRoleBadge({
    required this.role,
    this.invertedOnPrimary = false,
    super.key,
  });

  final CampusRole role;
  final bool invertedOnPrimary;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color accent = role.isTeacher
        ? AppColors.success
        : AppColors.primaryIndigo;
    final Color bgColor = invertedOnPrimary
        ? scheme.onPrimary.withValues(alpha: 0.18)
        : accent.withValues(alpha: 0.14);
    final Color fgColor = invertedOnPrimary ? scheme.onPrimary : accent;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: invertedOnPrimary
              ? scheme.onPrimary.withValues(alpha: 0.35)
              : accent.withValues(alpha: 0.32),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            role.isTeacher ? Icons.co_present_outlined : Icons.school_outlined,
            size: 12,
            color: fgColor,
          ),
          const SizedBox(width: 4),
          Text(
            role.label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: fgColor,
            ),
          ),
        ],
      ),
    );
  }
}

/// Strict role-aware identity block used everywhere in Campus Chat:
/// - **Student**: Name + `Student` badge + `ID: <id>` + `Dept: <department>`.
/// - **Teacher**: Name + `Teacher` badge ONLY (never Student ID or Department).
class CampusIdentityDisplay extends StatelessWidget {
  const CampusIdentityDisplay({
    required this.name,
    required this.role,
    this.studentId,
    this.department,
    this.nameStyle,
    this.metadataStyle,
    this.invertedOnPrimary = false,
    super.key,
  });

  final String name;
  final CampusRole role;
  final String? studentId;
  final String? department;
  final TextStyle? nameStyle;
  final TextStyle? metadataStyle;
  final bool invertedOnPrimary;

  static String resolveStudentId(String? raw) {
    if (raw != null && raw.trim().isNotEmpty) {
      return raw.trim();
    }
    return 'STU-1001';
  }

  static String resolveDepartment(String? raw) {
    if (raw != null && raw.trim().isNotEmpty) {
      return raw.trim();
    }
    return 'General Studies';
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextStyle effectiveNameStyle =
        nameStyle ??
        textTheme.titleSmall?.copyWith(
          color: invertedOnPrimary ? scheme.onPrimary : scheme.onSurface,
          fontWeight: FontWeight.w700,
        ) ??
        const TextStyle(fontWeight: FontWeight.w700);
    final TextStyle effectiveMetaStyle =
        metadataStyle ??
        textTheme.bodySmall?.copyWith(
          fontSize: 11.5,
          color: invertedOnPrimary
              ? scheme.onPrimary.withValues(alpha: 0.88)
              : scheme.onSurfaceVariant,
        ) ??
        const TextStyle(fontSize: 11.5);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Wrap(
          spacing: 6,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: effectiveNameStyle,
            ),
            CampusRoleBadge(
              role: role,
              invertedOnPrimary: invertedOnPrimary,
            ),
          ],
        ),
        if (role.isStudent) ...<Widget>[
          const SizedBox(height: 3),
          Wrap(
            spacing: 10,
            runSpacing: 2,
            children: <Widget>[
              Text(
                'ID: ${resolveStudentId(studentId)}',
                style: effectiveMetaStyle,
              ),
              Text(
                'Dept: ${resolveDepartment(department)}',
                style: effectiveMetaStyle,
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Unified Student & Teacher Campus Chat inbox (also handling Skill Exchange &
/// Marketplace threads).
class InboxScreen extends ConsumerStatefulWidget {
  const InboxScreen({super.key});

  @override
  ConsumerState<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends ConsumerState<InboxScreen> {
  _InboxRoleFilter _filter = _InboxRoleFilter.all;

  Future<void> _openEditIdentitySheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (BuildContext sheetContext) => const _EditChatIdentitySheet(),
    );
  }

  Future<void> _openNewChatSheet() async {
    final String? createdConversationId = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (BuildContext sheetContext) => const _NewCampusChatSheet(),
    );
    if (!mounted || createdConversationId == null) {
      return;
    }
    await context.push(AppRoutes.chatThreadPath(createdConversationId));
  }

  @override
  Widget build(BuildContext context) {
    final CommunityRepository repo = ref.watch(communityRepositoryProvider);
    final String myUserId = repo.activeUserId;
    final List<ConversationEntity> allConversations =
        ref.watch(conversationsProvider).value ?? const <ConversationEntity>[];
    final List<ConversationEntity> filteredConversations = allConversations
        .where(
          (ConversationEntity c) => _filter.matches(c.peerRoleFor(myUserId)),
        )
        .toList();
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final EdgeInsets pageHorizontal = ResponsiveLayout.horizontalPagePadding(
      context,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Messages'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Start New Chat',
            onPressed: _openNewChatSheet,
            icon: const Icon(Icons.rate_review_outlined),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openNewChatSheet,
        icon: const Icon(Icons.add_comment_rounded),
        label: const Text('New Chat'),
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Padding(
                  padding: pageHorizontal.add(
                    const EdgeInsets.only(
                      top: AppSpacing.sm,
                      bottom: AppSpacing.xs,
                    ),
                  ),
                  child: UniSphereCard(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Icon(
                              Icons.badge_outlined,
                              size: 16,
                              color: scheme.primary,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'My Chat Identity',
                                style: textTheme.labelLarge?.copyWith(
                                  color: scheme.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            TextButton.icon(
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.xs,
                                ),
                              ),
                              onPressed: _openEditIdentitySheet,
                              icon: const Icon(Icons.edit_outlined, size: 15),
                              label: const Text('Edit Identity'),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xxs),
                        CampusIdentityDisplay(
                          name: repo.activeUserName,
                          role: repo.activeUserRole,
                          studentId: repo.activeUserStudentId,
                          department: repo.activeUserDepartment,
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: pageHorizontal.add(
                    const EdgeInsets.only(bottom: AppSpacing.xs),
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _InboxRoleFilter.values.map((
                        _InboxRoleFilter item,
                      ) {
                        final bool selected = _filter == item;
                        return Padding(
                          padding: const EdgeInsets.only(right: AppSpacing.xs),
                          child: ChoiceChip(
                            label: Text(item.label),
                            selected: selected,
                            onSelected: (_) {
                              setState(() => _filter = item);
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
                Expanded(
                  child: filteredConversations.isEmpty
                      ? Center(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: UniSphereEmptyState(
                              icon: Icons.chat_bubble_outline_rounded,
                              title: _filter == _InboxRoleFilter.all
                                  ? 'No conversations yet'
                                  : 'No ${_filter.label.toLowerCase()} chats yet',
                              description:
                                  'Tap New Chat to message a Teacher or Student directly on UniSphere.',
                            ),
                          ),
                        )
                      : ListView.builder(
                          padding: pageHorizontal.add(
                            const EdgeInsets.only(
                              top: AppSpacing.xxs,
                              bottom: 88,
                            ),
                          ),
                          itemCount: filteredConversations.length,
                          itemBuilder: (BuildContext context, int index) {
                            final ConversationEntity conv =
                                filteredConversations[index];
                            final String peerName = conv.peerNameFor(myUserId);
                            final CampusRole peerRole = conv.peerRoleFor(
                              myUserId,
                            );
                            final String? peerStudentId = conv.peerStudentIdFor(
                              myUserId,
                            );
                            final String? peerDepartment = conv
                                .peerDepartmentFor(myUserId);

                            return Padding(
                              padding: const EdgeInsets.only(
                                bottom: AppSpacing.sm,
                              ),
                              child: UniSphereCard(
                                onTap: () => context.push(
                                  AppRoutes.chatThreadPath(conv.id),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    CircleAvatar(
                                      backgroundColor: peerRole.isTeacher
                                          ? AppColors.success.withValues(
                                              alpha: 0.16,
                                            )
                                          : scheme.primaryContainer,
                                      foregroundColor: peerRole.isTeacher
                                          ? AppColors.success
                                          : scheme.primary,
                                      child: Icon(
                                        peerRole.isTeacher
                                            ? Icons.co_present_outlined
                                            : Icons.school_outlined,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: <Widget>[
                                              Expanded(
                                                child: CampusIdentityDisplay(
                                                  name: peerName,
                                                  role: peerRole,
                                                  studentId: peerStudentId,
                                                  department: peerDepartment,
                                                ),
                                              ),
                                              const SizedBox(
                                                width: AppSpacing.xs,
                                              ),
                                              Text(
                                                DateTimeFormatter.formatShortDateTime(
                                                  conv.updatedAt,
                                                ),
                                                style: textTheme.bodySmall
                                                    ?.copyWith(fontSize: 11),
                                              ),
                                            ],
                                          ),
                                          if (conv.contextType !=
                                                  ConversationContextType
                                                      .direct ||
                                              conv.contextTitle !=
                                                  null) ...<Widget>[
                                            const SizedBox(height: 4),
                                            Wrap(
                                              spacing: 6,
                                              runSpacing: 2,
                                              crossAxisAlignment:
                                                  WrapCrossAlignment.center,
                                              children: <Widget>[
                                                if (conv.contextType !=
                                                    ConversationContextType
                                                        .direct)
                                                  StatusBadge(
                                                    label:
                                                        conv.contextType.label,
                                                    color:
                                                        AppColors.primaryIndigo,
                                                  ),
                                                if (conv.contextTitle != null &&
                                                    conv.contextTitle!
                                                        .trim()
                                                        .isNotEmpty)
                                                  Text(
                                                    conv.contextTitle!,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style:
                                                        textTheme.labelMedium,
                                                  ),
                                              ],
                                            ),
                                          ],
                                          const SizedBox(height: 4),
                                          Text(
                                            conv.lastMessagePreview ??
                                                'Tap to send the first message...',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: textTheme.bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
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

/// Modal bottom sheet allowing the user to edit/switch their own Student or
/// Teacher chat identity right inside the Chat screen.
class _EditChatIdentitySheet extends ConsumerStatefulWidget {
  const _EditChatIdentitySheet();

  @override
  ConsumerState<_EditChatIdentitySheet> createState() =>
      _EditChatIdentitySheetState();
}

class _EditChatIdentitySheetState
    extends ConsumerState<_EditChatIdentitySheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _studentIdController = TextEditingController();
  final TextEditingController _departmentController = TextEditingController();

  CampusRole _role = CampusRole.student;
  bool _hydrated = false;
  bool _saving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _studentIdController.dispose();
    _departmentController.dispose();
    super.dispose();
  }

  void _hydrateOnce(CommunityRepository repo) {
    if (_hydrated) {
      return;
    }
    _hydrated = true;
    _role = repo.activeUserRole;
    _nameController.text = repo.activeUserName;
    _studentIdController.text = repo.activeUserStudentId ?? '';
    _departmentController.text = repo.activeUserDepartment ?? '';
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false) || _saving) {
      return;
    }
    setState(() => _saving = true);
    try {
      final String cleanName = _nameController.text.trim();
      final String? cleanId = _role.isStudent
          ? _studentIdController.text.trim()
          : null;
      final String? cleanDept = _role.isStudent
          ? _departmentController.text.trim()
          : null;

      await ref.read(userPreferencesProvider.notifier).updateChatIdentity(
            role: _role,
            displayName: cleanName,
            studentIdNumber: cleanId,
            department: cleanDept,
          );

      final StudentProfile? existingProfile = ref
          .read(currentStudentProfileProvider)
          .value;
      if (existingProfile != null) {
        try {
          await ref
              .read(currentStudentProfileProvider.notifier)
              .saveProfile(
                existingProfile.copyWith(
                  fullName: cleanName,
                  role: _role,
                  studentIdNumber: cleanId,
                  clearStudentIdNumber: _role.isTeacher,
                  department: _role.isStudent
                      ? cleanDept
                      : existingProfile.department,
                ),
              );
        } catch (_) {
          // Offline / unconfigured backend fallback: local preferences already saved.
        }
      }

      if (mounted) {
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final CommunityRepository repo = ref.watch(communityRepositoryProvider);
    _hydrateOnce(repo);
    final TextTheme textTheme = Theme.of(context).textTheme;
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.xs,
          AppSpacing.lg,
          bottomInset + AppSpacing.lg,
        ),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text('My Chat Identity', style: textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                _role.isStudent
                    ? 'Students display Name, ID, Department, and Student role.'
                    : 'Teachers display Name and Teacher role.',
                style: textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.md),
              SegmentedButton<CampusRole>(
                segments: const <ButtonSegment<CampusRole>>[
                  ButtonSegment<CampusRole>(
                    value: CampusRole.student,
                    label: Text('Student'),
                    icon: Icon(Icons.school_outlined, size: 18),
                  ),
                  ButtonSegment<CampusRole>(
                    value: CampusRole.teacher,
                    label: Text('Teacher'),
                    icon: Icon(Icons.co_present_outlined, size: 18),
                  ),
                ],
                selected: <CampusRole>{_role},
                onSelectionChanged: (Set<CampusRole> selected) {
                  setState(() => _role = selected.first);
                },
              ),
              const SizedBox(height: AppSpacing.md),
              UniSphereTextField(
                label: _role.isTeacher ? 'Teacher Name' : 'Student Name',
                controller: _nameController,
                hintText: _role.isTeacher
                    ? 'e.g. Prof. Sarah Jenkins'
                    : 'e.g. Aarav Patel',
                prefixIcon: Icons.person_outline_rounded,
                validator: (String? v) => Validators.requiredText(
                  v,
                  fieldName: 'Name',
                  maxLength: 120,
                ),
              ),
              if (_role.isStudent) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                UniSphereTextField(
                  label: 'Student ID',
                  controller: _studentIdController,
                  hintText: 'e.g. STU-2041',
                  prefixIcon: Icons.badge_outlined,
                  validator: (String? v) => Validators.requiredText(
                    v,
                    fieldName: 'Student ID',
                    maxLength: 40,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                UniSphereTextField(
                  label: 'Department',
                  controller: _departmentController,
                  hintText: 'e.g. Computer Science',
                  prefixIcon: Icons.domain_outlined,
                  validator: (String? v) => Validators.requiredText(
                    v,
                    fieldName: 'Department',
                    maxLength: 150,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              UniSphereButton(
                label: 'Save Identity',
                icon: Icons.check_rounded,
                isLoading: _saving,
                expand: true,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Modal bottom sheet for starting a 1:1 conversation with a Teacher or Student
/// either from the Campus Directory or by entering recipient details directly.
class _NewCampusChatSheet extends ConsumerStatefulWidget {
  const _NewCampusChatSheet();

  @override
  ConsumerState<_NewCampusChatSheet> createState() =>
      _NewCampusChatSheetState();
}

class _NewCampusChatSheetState extends ConsumerState<_NewCampusChatSheet> {
  static const Uuid _uuid = Uuid();

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _studentIdController = TextEditingController();
  final TextEditingController _departmentController = TextEditingController();
  final TextEditingController _topicController = TextEditingController();

  CampusRole _recipientRole = CampusRole.teacher;
  _InboxRoleFilter _directoryFilter = _InboxRoleFilter.all;
  bool _initializedDefaultRole = false;
  bool _submitting = false;

  @override
  void dispose() {
    _nameController.dispose();
    _studentIdController.dispose();
    _departmentController.dispose();
    _topicController.dispose();
    super.dispose();
  }

  Future<void> _startWithMember(CampusDirectoryMember member) async {
    if (_submitting) {
      return;
    }
    setState(() => _submitting = true);
    try {
      final ConversationEntity conv = await ref
          .read(conversationsProvider.notifier)
          .openOrCreate(
            peerId: member.userId,
            peerName: member.displayName,
            peerRole: member.role,
            peerStudentId: member.role.isStudent
                ? member.studentIdNumber
                : null,
            peerDepartment: member.role.isStudent ? member.department : null,
            contextType: ConversationContextType.direct,
          );
      if (mounted) {
        Navigator.of(context).pop(conv.id);
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  Future<void> _startCustomChat() async {
    if (!(_formKey.currentState?.validate() ?? false) || _submitting) {
      return;
    }
    setState(() => _submitting = true);
    try {
      final String cleanName = _nameController.text.trim();
      final String? cleanStudentId = _recipientRole.isStudent
          ? _studentIdController.text.trim()
          : null;
      final String? cleanDepartment = _recipientRole.isStudent
          ? _departmentController.text.trim()
          : null;
      final String cleanTopic = _topicController.text.trim();

      final String slug = cleanName
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
          .replaceAll(RegExp(r'^-+|-+$'), '');
      final String peerId = _recipientRole.isStudent && cleanStudentId != null
          ? 'student-${cleanStudentId.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-')}'
          : 'teacher-${slug.isEmpty ? _uuid.v4() : slug}';

      final ConversationEntity conv = await ref
          .read(conversationsProvider.notifier)
          .openOrCreate(
            peerId: peerId,
            peerName: cleanName,
            peerRole: _recipientRole,
            peerStudentId: cleanStudentId,
            peerDepartment: cleanDepartment,
            contextType: ConversationContextType.direct,
            contextTitle: cleanTopic.isNotEmpty ? cleanTopic : null,
          );
      if (mounted) {
        Navigator.of(context).pop(conv.id);
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final CommunityRepository repo = ref.watch(communityRepositoryProvider);
    if (!_initializedDefaultRole) {
      _initializedDefaultRole = true;
      _recipientRole = repo.activeUserRole.isStudent
          ? CampusRole.teacher
          : CampusRole.student;
    }

    final List<CampusDirectoryMember> directory =
        ref.watch(campusDirectoryProvider).value ??
        const <CampusDirectoryMember>[];
    final List<CampusDirectoryMember> visibleMembers = directory
        .where((CampusDirectoryMember m) => _directoryFilter.matches(m.role))
        .toList();
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.xs,
            AppSpacing.lg,
            bottomInset + AppSpacing.lg,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'New Student & Teacher Chat',
                style: textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                'Select a Teacher or Student from the campus directory, or enter details to start a direct chat.',
                style: textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.md),
              Form(
                key: _formKey,
                child: UniSphereCard(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(
                        'Message Recipient Role',
                        style: textTheme.titleSmall,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      SegmentedButton<CampusRole>(
                        segments: const <ButtonSegment<CampusRole>>[
                          ButtonSegment<CampusRole>(
                            value: CampusRole.teacher,
                            label: Text('Teacher'),
                            icon: Icon(Icons.co_present_outlined, size: 18),
                          ),
                          ButtonSegment<CampusRole>(
                            value: CampusRole.student,
                            label: Text('Student'),
                            icon: Icon(Icons.school_outlined, size: 18),
                          ),
                        ],
                        selected: <CampusRole>{_recipientRole},
                        onSelectionChanged: (Set<CampusRole> selected) {
                          setState(() => _recipientRole = selected.first);
                        },
                      ),
                      const SizedBox(height: AppSpacing.md),
                      UniSphereTextField(
                        label: _recipientRole.isTeacher
                            ? 'Teacher Name'
                            : 'Student Name',
                        controller: _nameController,
                        hintText: _recipientRole.isTeacher
                            ? 'e.g. Prof. Sarah Jenkins'
                            : 'e.g. Aarav Patel',
                        prefixIcon: Icons.person_outline_rounded,
                        validator: (String? v) => Validators.requiredText(
                          v,
                          fieldName: _recipientRole.isTeacher
                              ? 'Teacher name'
                              : 'Student name',
                          maxLength: 120,
                        ),
                      ),
                      if (_recipientRole.isStudent) ...<Widget>[
                        const SizedBox(height: AppSpacing.sm),
                        UniSphereTextField(
                          label: 'Student ID',
                          controller: _studentIdController,
                          hintText: 'e.g. STU-2041',
                          prefixIcon: Icons.badge_outlined,
                          validator: (String? v) => Validators.requiredText(
                            v,
                            fieldName: 'Student ID',
                            maxLength: 40,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        UniSphereTextField(
                          label: 'Department',
                          controller: _departmentController,
                          hintText: 'e.g. Computer Science',
                          prefixIcon: Icons.domain_outlined,
                          validator: (String? v) => Validators.requiredText(
                            v,
                            fieldName: 'Department',
                            maxLength: 150,
                          ),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.sm),
                      UniSphereTextField(
                        label: 'Topic / Subject (Optional)',
                        controller: _topicController,
                        hintText: 'e.g. Office Hours or Study Project',
                        prefixIcon: Icons.topic_outlined,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      UniSphereButton(
                        label: 'Start Chat',
                        icon: Icons.send_rounded,
                        isLoading: _submitting,
                        expand: true,
                        onPressed: _startCustomChat,
                      ),
                    ],
                  ),
                ),
              ),
              if (directory.isNotEmpty) ...<Widget>[
                const SizedBox(height: AppSpacing.lg),
                Text('Campus Directory', style: textTheme.titleMedium),
                const SizedBox(height: AppSpacing.xs),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _InboxRoleFilter.values.map((
                      _InboxRoleFilter filter,
                    ) {
                      return Padding(
                        padding: const EdgeInsets.only(right: AppSpacing.xs),
                        child: ChoiceChip(
                          label: Text(filter.label),
                          selected: _directoryFilter == filter,
                          onSelected: (_) {
                            setState(() => _directoryFilter = filter);
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                ...visibleMembers.map((CampusDirectoryMember member) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                    child: UniSphereCard(
                      onTap: () => _startWithMember(member),
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      child: Row(
                        children: <Widget>[
                          CircleAvatar(
                            radius: 18,
                            backgroundColor: member.role.isTeacher
                                ? AppColors.success.withValues(alpha: 0.16)
                                : scheme.primaryContainer,
                            foregroundColor: member.role.isTeacher
                                ? AppColors.success
                                : scheme.primary,
                            child: Icon(
                              member.role.isTeacher
                                  ? Icons.co_present_outlined
                                  : Icons.school_outlined,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: CampusIdentityDisplay(
                              name: member.displayName,
                              role: member.role,
                              studentId: member.studentIdNumber,
                              department: member.department,
                            ),
                          ),
                          Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 18,
                            color: scheme.primary,
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Active 1:1 chat thread screen for Student–Teacher communication, Skill
/// Exchange, and Buyer-Seller messaging.
class ChatThreadScreen extends ConsumerStatefulWidget {
  const ChatThreadScreen({
    required this.conversationId,
    super.key,
  });

  final String conversationId;

  @override
  ConsumerState<ChatThreadScreen> createState() => _ChatThreadScreenState();
}

class _ChatThreadScreenState extends ConsumerState<ChatThreadScreen> {
  final TextEditingController _messageController = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final String text = _messageController.text.trim();
    if (text.isEmpty || _sending) {
      return;
    }
    setState(() => _sending = true);
    try {
      await ref.read(conversationsProvider.notifier).sendMessage(
            conversationId: widget.conversationId,
            body: text,
          );
      _messageController.clear();
    } finally {
      if (mounted) {
        setState(() => _sending = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final String myId = ref.watch(communityRepositoryProvider).activeUserId;
    final List<ConversationEntity> convs =
        ref.watch(conversationsProvider).value ?? const <ConversationEntity>[];
    ConversationEntity? conv;
    for (final ConversationEntity c in convs) {
      if (c.id == widget.conversationId) {
        conv = c;
        break;
      }
    }

    final CampusRole? peerRole = conv?.peerRoleFor(myId);
    final List<ChatMessageEntity> messages =
        ref.watch(chatMessagesProvider(widget.conversationId)).value ??
        const <ChatMessageEntity>[];
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: (peerRole != null && peerRole.isStudent)
            ? 74
            : kToolbarHeight,
        title: conv == null
            ? const Text('Conversation')
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  CampusIdentityDisplay(
                    name: conv.peerNameFor(myId),
                    role: conv.peerRoleFor(myId),
                    studentId: conv.peerStudentIdFor(myId),
                    department: conv.peerDepartmentFor(myId),
                  ),
                  if (conv.contextTitle != null &&
                      conv.contextTitle!.trim().isNotEmpty &&
                      conv.peerRoleFor(myId).isTeacher)
                    Text(
                      conv.contextTitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall,
                    ),
                ],
              ),
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              children: <Widget>[
                Expanded(
                  child: messages.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: Text(
                              'Say hello to start communicating on UniSphere.',
                              textAlign: TextAlign.center,
                              style: textTheme.bodyMedium,
                            ),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          itemCount: messages.length,
                          itemBuilder: (BuildContext context, int index) {
                            final ChatMessageEntity m = messages[index];
                            final bool isMine = m.senderId == myId;

                            return Align(
                              alignment: isMine
                                  ? Alignment.centerRight
                                  : Alignment.centerLeft,
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 340,
                                ),
                                child: Container(
                                  margin: const EdgeInsets.only(
                                    bottom: AppSpacing.sm,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.md,
                                    vertical: AppSpacing.sm,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isMine
                                        ? scheme.primary
                                        : scheme.surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(
                                      AppSpacing.radiusMd,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      CampusIdentityDisplay(
                                        name: m.senderName,
                                        role: m.senderRole,
                                        studentId: m.senderStudentId,
                                        department: m.senderDepartment,
                                        invertedOnPrimary: isMine,
                                        nameStyle: textTheme.labelLarge
                                            ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                              color: isMine
                                                  ? scheme.onPrimary
                                                  : scheme.onSurface,
                                            ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        m.body,
                                        style: textTheme.bodyMedium?.copyWith(
                                          color: isMine
                                              ? scheme.onPrimary
                                              : scheme.onSurface,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        DateTimeFormatter.formatShortDateTime(
                                          m.createdAt,
                                        ),
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: isMine
                                              ? scheme.onPrimary.withValues(
                                                  alpha: 0.75,
                                                )
                                              : scheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          controller: _messageController,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _send(),
                          decoration: const InputDecoration(
                            hintText: 'Write a message...',
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      IconButton.filled(
                        tooltip: 'Send message',
                        onPressed: _sending ? null : _send,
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
