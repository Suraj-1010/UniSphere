import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:unisphere/core/services/preferences_service.dart';
import 'package:unisphere/shared/models/social_models.dart';

/// Immutable local preferences & offline Campus Chat identity persisted across
/// app launches.
class UserPreferencesState {
  const UserPreferencesState({
    required this.currencyCode,
    required this.dailyStudyGoalMinutes,
    this.campusRole = CampusRole.student,
    this.chatDisplayName = 'Local Student',
    this.studentIdNumber = 'STU-1001',
    this.department = 'Computer Science',
  });

  final String currencyCode;
  final int dailyStudyGoalMinutes;
  final CampusRole campusRole;
  final String chatDisplayName;
  final String? studentIdNumber;
  final String? department;

  UserPreferencesState copyWith({
    String? currencyCode,
    int? dailyStudyGoalMinutes,
    CampusRole? campusRole,
    String? chatDisplayName,
    String? studentIdNumber,
    bool clearStudentIdNumber = false,
    String? department,
    bool clearDepartment = false,
  }) {
    return UserPreferencesState(
      currencyCode: currencyCode ?? this.currencyCode,
      dailyStudyGoalMinutes:
          dailyStudyGoalMinutes ?? this.dailyStudyGoalMinutes,
      campusRole: campusRole ?? this.campusRole,
      chatDisplayName: chatDisplayName ?? this.chatDisplayName,
      studentIdNumber: clearStudentIdNumber
          ? null
          : (studentIdNumber ?? this.studentIdNumber),
      department: clearDepartment ? null : (department ?? this.department),
    );
  }
}

class UserPreferencesNotifier extends Notifier<UserPreferencesState> {
  static const String _campusRoleKey = 'unisphere.pref.chat.campus_role';
  static const String _chatDisplayNameKey = 'unisphere.pref.chat.display_name';
  static const String _studentIdNumberKey = 'unisphere.pref.chat.student_id';
  static const String _departmentKey = 'unisphere.pref.chat.department';

  @override
  UserPreferencesState build() {
    final PreferencesService prefs = ref.watch(preferencesServiceProvider);
    final SharedPreferences raw = prefs.sharedPreferences;
    final CampusRole loadedRole = CampusRole.fromDb(
      raw.getString(_campusRoleKey),
    );
    final String loadedName =
        (raw.getString(_chatDisplayNameKey)?.trim().isNotEmpty ?? false)
            ? raw.getString(_chatDisplayNameKey)!.trim()
            : (loadedRole.isTeacher ? 'Campus Teacher' : 'Local Student');
    final String? rawStudentId = raw.getString(_studentIdNumberKey);
    final String? rawDept = raw.getString(_departmentKey);

    return UserPreferencesState(
      currencyCode: prefs.loadCurrencyCode(),
      dailyStudyGoalMinutes: prefs.loadDailyStudyGoalMinutes(),
      campusRole: loadedRole,
      chatDisplayName: loadedName,
      studentIdNumber: loadedRole.isStudent
          ? ((rawStudentId != null && rawStudentId.trim().isNotEmpty)
                ? rawStudentId.trim()
                : 'STU-1001')
          : null,
      department: loadedRole.isStudent
          ? ((rawDept != null && rawDept.trim().isNotEmpty)
                ? rawDept.trim()
                : 'Computer Science')
          : null,
    );
  }

  Future<void> updateCurrency(String currencyCode) async {
    final String normalized = currencyCode.toUpperCase();
    state = state.copyWith(currencyCode: normalized);
    await ref.read(preferencesServiceProvider).saveCurrencyCode(normalized);
  }

  Future<void> updateDailyStudyGoal(int minutes) async {
    if (minutes <= 0) {
      return;
    }
    state = state.copyWith(dailyStudyGoalMinutes: minutes);
    await ref.read(preferencesServiceProvider).saveDailyStudyGoalMinutes(
          minutes,
        );
  }

  Future<void> updateChatIdentity({
    required CampusRole role,
    required String displayName,
    String? studentIdNumber,
    String? department,
  }) async {
    final SharedPreferences raw = ref
        .read(preferencesServiceProvider)
        .sharedPreferences;
    final String cleanName = displayName.trim().isEmpty
        ? (role.isTeacher ? 'Campus Teacher' : 'Local Student')
        : displayName.trim();
    final String? cleanStudentId = role.isStudent
        ? ((studentIdNumber != null && studentIdNumber.trim().isNotEmpty)
              ? studentIdNumber.trim()
              : null)
        : null;
    final String? cleanDepartment = role.isStudent
        ? ((department != null && department.trim().isNotEmpty)
              ? department.trim()
              : null)
        : null;

    state = state.copyWith(
      campusRole: role,
      chatDisplayName: cleanName,
      studentIdNumber: cleanStudentId,
      clearStudentIdNumber: cleanStudentId == null,
      department: cleanDepartment,
      clearDepartment: cleanDepartment == null,
    );

    await raw.setString(_campusRoleKey, role.dbValue);
    await raw.setString(_chatDisplayNameKey, cleanName);
    if (cleanStudentId != null) {
      await raw.setString(_studentIdNumberKey, cleanStudentId);
    } else {
      await raw.remove(_studentIdNumberKey);
    }
    if (cleanDepartment != null) {
      await raw.setString(_departmentKey, cleanDepartment);
    } else {
      await raw.remove(_departmentKey);
    }
  }
}

final NotifierProvider<UserPreferencesNotifier, UserPreferencesState>
userPreferencesProvider =
    NotifierProvider<UserPreferencesNotifier, UserPreferencesState>(
      UserPreferencesNotifier.new,
    );
