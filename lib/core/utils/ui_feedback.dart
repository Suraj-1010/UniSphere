import 'package:flutter/material.dart';
import 'package:unisphere/core/errors/app_exception.dart';

void showMessage(BuildContext context, String text) {
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

/// Runs [action] and tells the student what went wrong if it fails.
/// Returns whether it succeeded.
Future<bool> guardUi(
  BuildContext context,
  Future<void> Function() action, {
  String? success,
}) async {
  try {
    await action();
    if (success != null && context.mounted) {
      showMessage(context, success);
    }
    return true;
  } on Object catch (e) {
    if (context.mounted) {
      showMessage(
        context,
        e is AppException
            ? e.message
            : 'Something went wrong. Check your connection and try again.',
      );
    }
    return false;
  }
}
