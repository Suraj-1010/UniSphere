import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/utils/validators.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/core/widgets/unisphere_text_field.dart';
import 'package:unisphere/features/community/domain/community_repository.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';
import 'package:unisphere/features/community/presentation/widgets/campus_identity.dart';
import 'package:unisphere/shared/models/social_models.dart';
import 'package:unisphere/shared/widgets/person_avatar.dart';
import 'package:uuid/uuid.dart';

/// Modal bottom sheet for starting a 1:1 conversation with a Teacher or Student
/// either from the Campus Directory or by entering recipient details directly.
class NewCampusChatSheet extends ConsumerStatefulWidget {
  const NewCampusChatSheet({super.key});

  @override
  ConsumerState<NewCampusChatSheet> createState() =>
      _NewCampusChatSheetState();
}

class _NewCampusChatSheetState extends ConsumerState<NewCampusChatSheet> {
  static const Uuid _uuid = Uuid();

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _studentIdController = TextEditingController();
  final TextEditingController _departmentController = TextEditingController();
  final TextEditingController _topicController = TextEditingController();

  CampusRole _recipientRole = CampusRole.teacher;
  InboxRoleFilter _directoryFilter = InboxRoleFilter.all;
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
                    children: InboxRoleFilter.values.map((
                      InboxRoleFilter filter,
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
                          PersonAvatar(
                            userId: member.userId,
                            name: member.displayName,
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
