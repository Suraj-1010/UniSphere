import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/core/widgets/unisphere_text_field.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';
import 'package:unisphere/shared/models/social_models.dart';
import 'package:uuid/uuid.dart';

/// Shared Trust & Safety sheets for reporting inappropriate content and
/// managing blocked student accounts across Community, Marketplace, and Skill
/// Exchange.
abstract final class ModerationSheets {
  static const Uuid _uuid = Uuid();

  static const List<String> _reportReasons = <String>[
    'Spam or misleading content',
    'Harassment or disrespectful behavior',
    'Academic dishonesty / exam cheating',
    'Suspicious or prohibited listing',
    'Other safety concern',
  ];

  static Future<void> showReportSheet(
    BuildContext context,
    WidgetRef ref, {
    required ReportTargetType targetType,
    required String targetId,
    required String targetLabel,
  }) async {
    String selectedReason = _reportReasons.first;
    final TextEditingController detailsCtrl = TextEditingController();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (BuildContext sheetCtx) {
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setModalState) {
            final TextTheme textTheme = Theme.of(ctx).textTheme;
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
                    Text('Report Content', style: textTheme.headlineSmall),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      'Reporting: $targetLabel',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: selectedReason,
                      items: _reportReasons.map((String reason) {
                        return DropdownMenuItem<String>(
                          value: reason,
                          child: Text(reason, overflow: TextOverflow.ellipsis),
                        );
                      }).toList(),
                      onChanged: (String? value) {
                        if (value != null) {
                          setModalState(() => selectedReason = value);
                        }
                      },
                    ),
                    const SizedBox(height: AppSpacing.md),
                    UniSphereTextField(
                      label: 'Additional Context (Optional)',
                      controller: detailsCtrl,
                      maxLines: 3,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    UniSphereButton(
                      label: 'Submit Report',
                      icon: Icons.flag_outlined,
                      variant: UniSphereButtonVariant.destructive,
                      expand: true,
                      onPressed: () async {
                        final String reporterId = ref
                            .read(communityRepositoryProvider)
                            .activeUserId;
                        await ref
                            .read(communityRepositoryProvider)
                            .submitReport(
                              ContentReportEntity(
                                id: _uuid.v4(),
                                reporterId: reporterId,
                                targetType: targetType,
                                targetId: targetId,
                                reason: selectedReason,
                                details: detailsCtrl.text,
                                createdAt: DateTime.now(),
                              ),
                            );
                        if (ctx.mounted) {
                          Navigator.of(ctx).pop();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Report submitted for moderation review.',
                              ),
                            ),
                          );
                        }
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  static Future<void> showBlockedUsersSheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => const _BlockedUsersSheetBody(),
    );
  }
}

class _BlockedUsersSheetBody extends ConsumerWidget {
  const _BlockedUsersSheetBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<BlockedUserEntry> blocked =
        ref.watch(blockedUsersProvider).value ?? const <BlockedUserEntry>[];
    final TextTheme textTheme = Theme.of(context).textTheme;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text('Blocked Users', style: textTheme.headlineSmall),
            const SizedBox(height: AppSpacing.xs),
            if (blocked.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
                child: Text(
                  'You have not blocked any users.',
                  style: textTheme.bodyMedium,
                ),
              )
            else
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: blocked.length,
                  itemBuilder: (BuildContext context, int index) {
                    final BlockedUserEntry entry = blocked[index];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.block_rounded),
                      title: Text(entry.blockedUserName),
                      trailing: TextButton(
                        onPressed: () => ref
                            .read(blockedUsersProvider.notifier)
                            .unblockUser(entry.blockedUserId),
                        child: const Text('Unblock'),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
