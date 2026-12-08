import 'package:flutter/material.dart';

/// Academic course entity mapped to `public.courses`.
class CourseEntity {
  const CourseEntity({
    required this.id,
    required this.userId,
    required this.name,
    required this.credits,
    required this.professorName,
    this.courseCode,
    this.description,
    this.professorEmail,
    this.colorHex = '#4F46E5',
    this.isSynced = false,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String userId;
  final String? courseCode;
  final String name;
  final String? description;
  final double credits;
  final String professorName;
  final String? professorEmail;
  final String colorHex;
  final bool isSynced;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  static const List<String> paletteHexOptions = <String>[
    '#2563EB',
    '#4F46E5',
    '#7C3AED',
    '#0EA5E9',
    '#10B981',
    '#F59E0B',
    '#EC4899',
  ];

  String get displayTitle {
    final String? code = courseCode?.trim();
    if (code != null && code.isNotEmpty) {
      return '$code • $name';
    }
    return name;
  }

  Color get accentColor {
    final String cleaned = colorHex.replaceFirst('#', '');
    final int? parsed = int.tryParse('FF$cleaned', radix: 16);
    return parsed != null ? Color(parsed) : const Color(0xFF4F46E5);
  }

  CourseEntity copyWith({
    String? courseCode,
    String? name,
    String? description,
    double? credits,
    String? professorName,
    String? professorEmail,
    String? colorHex,
    bool? isSynced,
  }) {
    return CourseEntity(
      id: id,
      userId: userId,
      courseCode: courseCode ?? this.courseCode,
      name: name ?? this.name,
      description: description ?? this.description,
      credits: credits ?? this.credits,
      professorName: professorName ?? this.professorName,
      professorEmail: professorEmail ?? this.professorEmail,
      colorHex: colorHex ?? this.colorHex,
      isSynced: isSynced ?? this.isSynced,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'user_id': userId,
      'course_code': _nullIfBlank(courseCode),
      'name': name.trim(),
      'description': _nullIfBlank(description),
      'credits': credits,
      'professor_name': professorName.trim(),
      'professor_email': _nullIfBlank(professorEmail),
      'color_hex': colorHex,
      'is_synced': isSynced,
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
      if (updatedAt != null) 'updated_at': updatedAt!.toIso8601String(),
    };
  }

  factory CourseEntity.fromJson(
    Map<String, dynamic> json, {
    bool? syncedOverride,
  }) {
    return CourseEntity(
      id: json['id'] as String,
      userId: (json['user_id'] as String?) ?? 'local',
      courseCode: json['course_code'] as String?,
      name: (json['name'] as String?) ?? '',
      description: json['description'] as String?,
      credits: (json['credits'] as num?)?.toDouble() ?? 3.0,
      professorName: (json['professor_name'] as String?) ?? '',
      professorEmail: json['professor_email'] as String?,
      colorHex: (json['color_hex'] as String?) ?? '#4F46E5',
      isSynced: syncedOverride ?? ((json['is_synced'] as bool?) ?? false),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'] as String)
          : null,
    );
  }

  static String? _nullIfBlank(String? value) {
    if (value == null) {
      return null;
    }
    final String trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}
