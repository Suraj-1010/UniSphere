import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/utils/ui_feedback.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';
import 'package:unisphere/shared/models/social_models.dart';

/// Finds or starts my direct chat with someone, using what the campus
/// directory knows about them.
Future<ConversationEntity> openDirectChatWith(
  WidgetRef ref, {
  required String userId,
  required String name,
  CampusRole role = CampusRole.student,
}) async {
  CampusDirectoryMember? member;
  for (final CampusDirectoryMember m in await ref.read(
    campusDirectoryProvider.future,
  )) {
    if (m.userId == userId) {
      member = m;
    }
  }
  return ref.read(conversationsProvider.notifier).openOrCreate(
        peerId: userId,
        peerName: member?.displayName ?? name,
        peerRole: member?.role ?? role,
        peerStudentId: member?.studentIdNumber,
        peerDepartment: member?.department,
        contextType: ConversationContextType.direct,
      );
}

/// Opens the chat screen with someone.
Future<void> messagePerson(
  BuildContext context,
  WidgetRef ref, {
  required String userId,
  required String name,
  CampusRole role = CampusRole.student,
}) => guardUi(context, () async {
  final ConversationEntity chat = await openDirectChatWith(
    ref,
    userId: userId,
    name: name,
    role: role,
  );
  if (context.mounted) {
    context.push(AppRoutes.chatThreadPath(chat.id)).ignore();
  }
});
