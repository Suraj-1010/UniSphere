/// Shared domain models for Direct Messaging (`conversations`, `messages`),
/// Campus Roles (`student`, `teacher`), Directory Members, and Trust & Safety
/// Moderation (`user_blocks`, `content_reports`).
enum CampusRole {
  student('student', 'Student'),
  teacher('teacher', 'Teacher');

  const CampusRole(this.dbValue, this.label);

  final String dbValue;
  final String label;

  bool get isStudent => this == CampusRole.student;
  bool get isTeacher => this == CampusRole.teacher;

  static CampusRole fromDb(String? raw) {
    if (raw == null) {
      return CampusRole.student;
    }
    final String normalized = raw.trim().toLowerCase();
    for (final CampusRole r in CampusRole.values) {
      if (r.dbValue == normalized) {
        return r;
      }
    }
    return CampusRole.student;
  }
}

/// Public campus directory entry representing a Student or Teacher available
/// for 1:1 campus chat.
class CampusDirectoryMember {
  const CampusDirectoryMember({
    required this.userId,
    required this.displayName,
    this.role = CampusRole.student,
    this.studentIdNumber,
    this.department,
    this.universityName,
    this.avatarUrl,
    this.bio,
  });

  final String userId;
  final String displayName;
  final CampusRole role;
  final String? studentIdNumber;
  final String? department;
  final String? universityName;
  final String? avatarUrl;
  final String? bio;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'user_id': userId,
        'display_name': displayName,
        'campus_role': role.dbValue,
        'student_id_number': role.isStudent ? studentIdNumber : null,
        'department': role.isStudent ? department : null,
        'university_name': universityName,
        'avatar_url': avatarUrl,
        'bio': bio,
      };

  factory CampusDirectoryMember.fromJson(Map<String, dynamic> json) {
    final CampusRole parsedRole = CampusRole.fromDb(
      json['campus_role'] as String?,
    );
    return CampusDirectoryMember(
      userId: json['user_id'] as String,
      displayName: (json['display_name'] as String?) ?? parsedRole.label,
      role: parsedRole,
      studentIdNumber: parsedRole.isStudent
          ? (json['student_id_number'] as String?)
          : null,
      department: json['department'] as String?,
      universityName: json['university_name'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      bio: json['bio'] as String?,
    );
  }
}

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
    this.participantOneRole = CampusRole.student,
    this.participantOneStudentId,
    this.participantOneDepartment,
    this.participantTwoRole = CampusRole.student,
    this.participantTwoStudentId,
    this.participantTwoDepartment,
    this.contextType = ConversationContextType.direct,
    this.contextTitle,
    this.lastMessagePreview,
  });

  final String id;
  final String participantOneId;
  final String participantOneName;
  final CampusRole participantOneRole;
  final String? participantOneStudentId;
  final String? participantOneDepartment;
  final String participantTwoId;
  final String participantTwoName;
  final CampusRole participantTwoRole;
  final String? participantTwoStudentId;
  final String? participantTwoDepartment;
  final ConversationContextType contextType;
  final String? contextTitle;
  final String? lastMessagePreview;
  final DateTime updatedAt;

  String peerIdFor(String myUserId) =>
      participantOneId == myUserId ? participantTwoId : participantOneId;

  String peerNameFor(String myUserId) =>
      participantOneId == myUserId ? participantTwoName : participantOneName;

  CampusRole peerRoleFor(String myUserId) =>
      participantOneId == myUserId ? participantTwoRole : participantOneRole;

  String? peerStudentIdFor(String myUserId) => participantOneId == myUserId
      ? participantTwoStudentId
      : participantOneStudentId;

  String? peerDepartmentFor(String myUserId) => participantOneId == myUserId
      ? participantTwoDepartment
      : participantOneDepartment;

  ConversationEntity copyWith({
    String? participantOneName,
    CampusRole? participantOneRole,
    String? participantOneStudentId,
    bool clearParticipantOneStudentId = false,
    String? participantOneDepartment,
    bool clearParticipantOneDepartment = false,
    String? participantTwoName,
    CampusRole? participantTwoRole,
    String? participantTwoStudentId,
    bool clearParticipantTwoStudentId = false,
    String? participantTwoDepartment,
    bool clearParticipantTwoDepartment = false,
    String? lastMessagePreview,
    DateTime? updatedAt,
  }) {
    return ConversationEntity(
      id: id,
      participantOneId: participantOneId,
      participantOneName: participantOneName ?? this.participantOneName,
      participantOneRole: participantOneRole ?? this.participantOneRole,
      participantOneStudentId: clearParticipantOneStudentId
          ? null
          : (participantOneStudentId ?? this.participantOneStudentId),
      participantOneDepartment: clearParticipantOneDepartment
          ? null
          : (participantOneDepartment ?? this.participantOneDepartment),
      participantTwoId: participantTwoId,
      participantTwoName: participantTwoName ?? this.participantTwoName,
      participantTwoRole: participantTwoRole ?? this.participantTwoRole,
      participantTwoStudentId: clearParticipantTwoStudentId
          ? null
          : (participantTwoStudentId ?? this.participantTwoStudentId),
      participantTwoDepartment: clearParticipantTwoDepartment
          ? null
          : (participantTwoDepartment ?? this.participantTwoDepartment),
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
        'participant_one_role': participantOneRole.dbValue,
        'participant_one_student_id': participantOneRole.isStudent
            ? participantOneStudentId
            : null,
        'participant_one_department': participantOneRole.isStudent
            ? participantOneDepartment
            : null,
        'participant_two_id': participantTwoId,
        'participant_two_name': participantTwoName,
        'participant_two_role': participantTwoRole.dbValue,
        'participant_two_student_id': participantTwoRole.isStudent
            ? participantTwoStudentId
            : null,
        'participant_two_department': participantTwoRole.isStudent
            ? participantTwoDepartment
            : null,
        'context_type': contextType.dbValue,
        'context_title': contextTitle,
        'last_message_preview': lastMessagePreview,
        'updated_at': updatedAt.toUtc().toIso8601String(),
      };

  factory ConversationEntity.fromJson(Map<String, dynamic> json) {
    final CampusRole p1Role = CampusRole.fromDb(
      json['participant_one_role'] as String?,
    );
    final CampusRole p2Role = CampusRole.fromDb(
      json['participant_two_role'] as String?,
    );
    return ConversationEntity(
      id: json['id'] as String,
      participantOneId: json['participant_one_id'] as String,
      participantOneName: (json['participant_one_name'] as String?) ?? 'Peer',
      participantOneRole: p1Role,
      participantOneStudentId: p1Role.isStudent
          ? (json['participant_one_student_id'] as String?)
          : null,
      participantOneDepartment: p1Role.isStudent
          ? (json['participant_one_department'] as String?)
          : null,
      participantTwoId: json['participant_two_id'] as String,
      participantTwoName: (json['participant_two_name'] as String?) ?? 'Peer',
      participantTwoRole: p2Role,
      participantTwoStudentId: p2Role.isStudent
          ? (json['participant_two_student_id'] as String?)
          : null,
      participantTwoDepartment: p2Role.isStudent
          ? (json['participant_two_department'] as String?)
          : null,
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
    this.senderRole = CampusRole.student,
    this.senderStudentId,
    this.senderDepartment,
  });

  final String id;
  final String conversationId;
  final String senderId;
  final String senderName;
  final CampusRole senderRole;
  final String? senderStudentId;
  final String? senderDepartment;
  final String body;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'conversation_id': conversationId,
        'sender_id': senderId,
        'sender_name': senderName,
        'sender_role': senderRole.dbValue,
        'sender_student_id': senderRole.isStudent ? senderStudentId : null,
        'sender_department': senderRole.isStudent ? senderDepartment : null,
        'body': body.trim(),
        'created_at': createdAt.toUtc().toIso8601String(),
      };

  factory ChatMessageEntity.fromJson(Map<String, dynamic> json) {
    final CampusRole parsedRole = CampusRole.fromDb(
      json['sender_role'] as String?,
    );
    return ChatMessageEntity(
      id: json['id'] as String,
      conversationId: json['conversation_id'] as String,
      senderId: json['sender_id'] as String,
      senderName: (json['sender_name'] as String?) ?? parsedRole.label,
      senderRole: parsedRole,
      senderStudentId: parsedRole.isStudent
          ? (json['sender_student_id'] as String?)
          : null,
      senderDepartment: parsedRole.isStudent
          ? (json['sender_department'] as String?)
          : null,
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
