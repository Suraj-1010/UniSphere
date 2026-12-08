/// Input validation helpers for authentication and student profile forms.
abstract final class Validators {
  static final RegExp _emailPattern = RegExp(
    r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$',
  );

  static String? email(String? value) {
    final String trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) {
      return 'Email address is required.';
    }
    if (!_emailPattern.hasMatch(trimmed)) {
      return 'Enter a valid email address.';
    }
    return null;
  }

  static String? loginPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Password is required.';
    }
    return null;
  }

  static String? strongPassword(String? value) {
    final String raw = value ?? '';
    if (raw.isEmpty) {
      return 'Password is required.';
    }
    if (raw.length < 8) {
      return 'Password must be at least 8 characters long.';
    }
    if (!RegExp(r'[A-Za-z]').hasMatch(raw) || !RegExp(r'\d').hasMatch(raw)) {
      return 'Include at least one letter and one number.';
    }
    return null;
  }

  static String? confirmPassword(String? value, String original) {
    if (value == null || value.isEmpty) {
      return 'Please confirm your password.';
    }
    if (value != original) {
      return 'Passwords do not match.';
    }
    return null;
  }

  static String? requiredText(
    String? value, {
    required String fieldName,
    int minLength = 2,
    int maxLength = 150,
  }) {
    final String trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) {
      return '$fieldName is required.';
    }
    if (trimmed.length < minLength) {
      return '$fieldName must be at least $minLength characters.';
    }
    if (trimmed.length > maxLength) {
      return '$fieldName must be at most $maxLength characters.';
    }
    return null;
  }

  static String? optionalMaxLength(
    String? value, {
    required String fieldName,
    required int maxLength,
  }) {
    final String trimmed = (value ?? '').trim();
    if (trimmed.length > maxLength) {
      return '$fieldName must be at most $maxLength characters.';
    }
    return null;
  }
}
