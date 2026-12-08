/// Domain entities and reciprocal matching logic for Module 6: Student Skill
/// Exchange.
class SkillProfileEntity {
  const SkillProfileEntity({
    required this.id,
    required this.userId,
    required this.studentName,
    required this.teachSkills,
    required this.learnSkills,
    this.universityName,
    this.bio,
    this.availabilityNote,
    this.ratingAverage = 0.0,
    this.ratingCount = 0,
    this.isSynced = false,
  });

  final String id;
  final String userId;
  final String studentName;
  final String? universityName;
  final String? bio;
  final List<String> teachSkills;
  final List<String> learnSkills;
  final String? availabilityNote;
  final double ratingAverage;
  final int ratingCount;
  final bool isSynced;

  SkillProfileEntity copyWith({
    String? studentName,
    String? universityName,
    String? bio,
    List<String>? teachSkills,
    List<String>? learnSkills,
    String? availabilityNote,
    double? ratingAverage,
    int? ratingCount,
    bool? isSynced,
  }) {
    return SkillProfileEntity(
      id: id,
      userId: userId,
      studentName: studentName ?? this.studentName,
      universityName: universityName ?? this.universityName,
      bio: bio ?? this.bio,
      teachSkills: teachSkills ?? this.teachSkills,
      learnSkills: learnSkills ?? this.learnSkills,
      availabilityNote: availabilityNote ?? this.availabilityNote,
      ratingAverage: ratingAverage ?? this.ratingAverage,
      ratingCount: ratingCount ?? this.ratingCount,
      isSynced: isSynced ?? this.isSynced,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'user_id': userId,
        'student_name': studentName.trim(),
        'university_name': universityName,
        'bio': bio,
        'teach_skills': teachSkills,
        'learn_skills': learnSkills,
        'availability_note': availabilityNote,
        'rating_average': ratingAverage,
        'rating_count': ratingCount,
        'is_synced': isSynced,
      };

  factory SkillProfileEntity.fromJson(
    Map<String, dynamic> json, {
    bool? syncedOverride,
  }) {
    final List<dynamic> rawTeach =
        (json['teach_skills'] as List<dynamic>?) ?? const <dynamic>[];
    final List<dynamic> rawLearn =
        (json['learn_skills'] as List<dynamic>?) ?? const <dynamic>[];
    return SkillProfileEntity(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      studentName: (json['student_name'] as String?) ?? 'Student',
      universityName: json['university_name'] as String?,
      bio: json['bio'] as String?,
      teachSkills: rawTeach.map((dynamic e) => e.toString()).toList(),
      learnSkills: rawLearn.map((dynamic e) => e.toString()).toList(),
      availabilityNote: json['availability_note'] as String?,
      ratingAverage: (json['rating_average'] as num?)?.toDouble() ?? 0.0,
      ratingCount: (json['rating_count'] as num?)?.toInt() ?? 0,
      isSynced: syncedOverride ?? ((json['is_synced'] as bool?) ?? false),
    );
  }
}

enum SkillRequestStatus {
  pending,
  accepted,
  rejected,
  completed;

  String get label => switch (this) {
        SkillRequestStatus.pending => 'Pending',
        SkillRequestStatus.accepted => 'Accepted',
        SkillRequestStatus.rejected => 'Declined',
        SkillRequestStatus.completed => 'Completed',
      };

  static SkillRequestStatus fromDb(String raw) {
    for (final SkillRequestStatus s in SkillRequestStatus.values) {
      if (s.name == raw) {
        return s;
      }
    }
    return SkillRequestStatus.pending;
  }
}

class SkillRequestEntity {
  const SkillRequestEntity({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.recipientId,
    required this.recipientName,
    required this.skillToLearn,
    required this.skillOffered,
    required this.createdAt,
    this.message,
    this.status = SkillRequestStatus.pending,
    this.scheduledAt,
    this.rating,
    this.reviewComment,
    this.isSynced = false,
  });

  final String id;
  final String senderId;
  final String senderName;
  final String recipientId;
  final String recipientName;
  final String skillToLearn;
  final String skillOffered;
  final String? message;
  final SkillRequestStatus status;
  final DateTime? scheduledAt;
  final int? rating;
  final String? reviewComment;
  final DateTime createdAt;
  final bool isSynced;

  SkillRequestEntity copyWith({
    SkillRequestStatus? status,
    DateTime? scheduledAt,
    int? rating,
    String? reviewComment,
    bool? isSynced,
  }) {
    return SkillRequestEntity(
      id: id,
      senderId: senderId,
      senderName: senderName,
      recipientId: recipientId,
      recipientName: recipientName,
      skillToLearn: skillToLearn,
      skillOffered: skillOffered,
      message: message,
      status: status ?? this.status,
      scheduledAt: scheduledAt ?? this.scheduledAt,
      rating: rating ?? this.rating,
      reviewComment: reviewComment ?? this.reviewComment,
      createdAt: createdAt,
      isSynced: isSynced ?? this.isSynced,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'sender_id': senderId,
        'sender_name': senderName,
        'recipient_id': recipientId,
        'recipient_name': recipientName,
        'skill_to_learn': skillToLearn,
        'skill_offered': skillOffered,
        'message': message,
        'status': status.name,
        'scheduled_at': scheduledAt?.toUtc().toIso8601String(),
        'rating': rating,
        'review_comment': reviewComment,
        'created_at': createdAt.toUtc().toIso8601String(),
        'is_synced': isSynced,
      };

  factory SkillRequestEntity.fromJson(
    Map<String, dynamic> json, {
    bool? syncedOverride,
  }) {
    return SkillRequestEntity(
      id: json['id'] as String,
      senderId: json['sender_id'] as String,
      senderName: (json['sender_name'] as String?) ?? 'Student',
      recipientId: json['recipient_id'] as String,
      recipientName: (json['recipient_name'] as String?) ?? 'Peer',
      skillToLearn: (json['skill_to_learn'] as String?) ?? '',
      skillOffered: (json['skill_offered'] as String?) ?? '',
      message: json['message'] as String?,
      status: SkillRequestStatus.fromDb((json['status'] as String?) ?? 'pending'),
      scheduledAt: json['scheduled_at'] != null
          ? DateTime.tryParse(json['scheduled_at'] as String)?.toLocal()
          : null,
      rating: (json['rating'] as num?)?.toInt(),
      reviewComment: json['review_comment'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
      isSynced: syncedOverride ?? ((json['is_synced'] as bool?) ?? false),
    );
  }
}

/// Ranked peer match computed by [SkillMatcher].
class SkillMatchCandidate {
  const SkillMatchCandidate({
    required this.profile,
    required this.matchedSkillsToLearn,
    required this.matchedSkillsToTeach,
    required this.score,
  });

  final SkillProfileEntity profile;

  /// Skills this peer CAN TEACH that the current user WANTS TO LEARN.
  final List<String> matchedSkillsToLearn;

  /// Skills the current user CAN TEACH that this peer WANTS TO LEARN.
  final List<String> matchedSkillsToTeach;

  final int score;

  bool get isReciprocalSwap =>
      matchedSkillsToLearn.isNotEmpty && matchedSkillsToTeach.isNotEmpty;
}

/// Maintainable, deterministic skill-matching algorithm.
abstract final class SkillMatcher {
  static List<SkillMatchCandidate> rankCandidates({
    required SkillProfileEntity? myProfile,
    required List<SkillProfileEntity> allProfiles,
    required String myUserId,
    Set<String> blockedUserIds = const <String>{},
  }) {
    final Set<String> myWantedLower = (myProfile?.learnSkills ?? const <String>[])
        .map((String s) => s.trim().toLowerCase())
        .where((String s) => s.isNotEmpty)
        .toSet();
    final Set<String> myTeachLower = (myProfile?.teachSkills ?? const <String>[])
        .map((String s) => s.trim().toLowerCase())
        .where((String s) => s.isNotEmpty)
        .toSet();

    final List<SkillMatchCandidate> results = <SkillMatchCandidate>[];
    for (final SkillProfileEntity peer in allProfiles) {
      if (peer.userId == myUserId || blockedUserIds.contains(peer.userId)) {
        continue;
      }

      final List<String> toLearn = peer.teachSkills
          .where((String s) => myWantedLower.contains(s.trim().toLowerCase()))
          .toList();
      final List<String> toTeach = peer.learnSkills
          .where((String s) => myTeachLower.contains(s.trim().toLowerCase()))
          .toList();

      final bool reciprocal = toLearn.isNotEmpty && toTeach.isNotEmpty;
      final int score =
          (toLearn.length * 25) +
          (toTeach.length * 20) +
          (reciprocal ? 30 : 0) +
          (peer.ratingAverage * 2).round();

      results.add(
        SkillMatchCandidate(
          profile: peer,
          matchedSkillsToLearn: toLearn,
          matchedSkillsToTeach: toTeach,
          score: score,
        ),
      );
    }

    results.sort((SkillMatchCandidate a, SkillMatchCandidate b) {
      final int scoreCompare = b.score.compareTo(a.score);
      if (scoreCompare != 0) {
        return scoreCompare;
      }
      return a.profile.studentName.toLowerCase().compareTo(
        b.profile.studentName.toLowerCase(),
      );
    });
    return results;
  }
}
