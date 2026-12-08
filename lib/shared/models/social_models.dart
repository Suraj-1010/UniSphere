/// Shared domain models for Direct Messaging (`conversations`, `messages`) and
/// Trust & Safety Moderation (`user_blocks`, `content_reports`).
enum ConversationContextType {
  direct('direct', 'Direct Chat'),
  skillExchange('skill_exchange', 'Skill Exchange'),
  marketplace('marketplace', 'Marketplace');

  const ConversationContextType(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static ConversationContextType fromDb(String raw) {
    for (final ConversationContextType t in ConversationContextType.values) {
      if (t.dbValue == raw) {
        return t;
      }
    }
    return ConversationContextType.direct;
  }
}

class ConversationEntity {
  const ConversationEntity({
    required this.id,
    required this.participantOneId,
    required this.participantOneName,
    required this.participantTwoId,
    required this.participantTwoName,
    required this.updatedAt,
    this.contextType = ConversationContextType.direct,
    this.contextTitle,
    this.lastMessagePreview,
  });

  final String id;
  final String participantOneId;
  final String participantOneName;
  final String participantTwoId;
  final String participantTwoName;
  final ConversationContextType contextType;
  final String? contextTitle;
  final String? lastMessagePreview;
  final DateTime updatedAt;

  String peerIdFor(String myUserId) =>
      participantOneId == myUserId ? participantTwoId : participantOneId;

  String peerNameFor(String myUserId) =>
      participantOneId == myUserId ? participantTwoName : participantOneName;

  ConversationEntity copyWith({
    String? lastMessagePreview,
    DateTime? updatedAt,
  }) {
    return ConversationEntity(
      id: id,
      participantOneId: participantOneId,
      participantOneName: participantOneName,
      participantTwoId: participantTwoId,
      participantTwoName: participantTwoName,
      contextType: contextType,
      contextTitle: contextTitle,
      lastMessagePreview: lastMessagePreview ?? this.lastMessagePreview,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'participant_one_id': participantOneId,
        'participant_one_name': participantOneName,
        'participant_two_id': participantTwoId,
        'participant_two_name': participantTwoName,
        'context_type': contextType.dbValue,
        'context_title': contextTitle,
        'last_message_preview': lastMessagePreview,
        'updated_at': updatedAt.toUtc().toIso8601String(),
      };

  factory ConversationEntity.fromJson(Map<String, dynamic> json) {
    return ConversationEntity(
      id: json['id'] as String,
      participantOneId: json['participant_one_id'] as String,
      participantOneName: (json['participant_one_name'] as String?) ?? 'Peer',
      participantTwoId: json['participant_two_id'] as String,
      participantTwoName: (json['participant_two_name'] as String?) ?? 'Peer',
      contextType: ConversationContextType.fromDb(
        (json['context_type'] as String?) ?? 'direct',
      ),
      contextTitle: json['context_title'] as String?,
      lastMessagePreview: json['last_message_preview'] as String?,
      updatedAt: DateTime.parse(json['updated_at'] as String).toLocal(),
    );
  }
}

class ChatMessageEntity {
  const ChatMessageEntity({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.senderName,
    required this.body,
    required this.createdAt,
  });

  final String id;
  final String conversationId;
  final String senderId;
  final String senderName;
  final String body;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'conversation_id': conversationId,
        'sender_id': senderId,
        'sender_name': senderName,
        'body': body.trim(),
        'created_at': createdAt.toUtc().toIso8601String(),
      };

  factory ChatMessageEntity.fromJson(Map<String, dynamic> json) {
    return ChatMessageEntity(
      id: json['id'] as String,
      conversationId: json['conversation_id'] as String,
      senderId: json['sender_id'] as String,
      senderName: (json['sender_name'] as String?) ?? 'Student',
      body: (json['body'] as String?) ?? '',
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
    );
  }
}

enum ReportTargetType { post, comment, listing, user }

class ContentReportEntity {
  const ContentReportEntity({
    required this.id,
    required this.reporterId,
    required this.targetType,
    required this.targetId,
    required this.reason,
    this.details,
    required this.createdAt,
  });

  final String id;
  final String reporterId;
  final ReportTargetType targetType;
  final String targetId;
  final String reason;
  final String? details;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'reporter_id': reporterId,
        'target_type': targetType.name,
        'target_id': targetId,
        'reason': reason.trim(),
        'details': (details != null && details!.trim().isNotEmpty)
            ? details!.trim()
            : null,
        'created_at': createdAt.toUtc().toIso8601String(),
      };
}

class BlockedUserEntry {
  const BlockedUserEntry({
    required this.blockedUserId,
    required this.blockedUserName,
    required this.blockedAt,
  });

  final String blockedUserId;
  final String blockedUserName;
  final DateTime blockedAt;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'blocked_user_id': blockedUserId,
        'blocked_user_name': blockedUserName,
        'created_at': blockedAt.toUtc().toIso8601String(),
      };

  factory BlockedUserEntry.fromJson(Map<String, dynamic> json) {
    return BlockedUserEntry(
      blockedUserId: json['blocked_user_id'] as String,
      blockedUserName: (json['blocked_user_name'] as String?) ?? 'User',
      blockedAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String).toLocal()
          : DateTime.now(),
    );
  }
}
