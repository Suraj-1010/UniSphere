import 'package:flutter/material.dart';

/// Descriptor for a quick-access feature tile on the Dashboard or Profile menu.
class ModuleShortcut {
  const ModuleShortcut({
    required this.title,
    required this.subtitle,
    required this.route,
    required this.icon,
    required this.accentColor,
  });

  final String title;
  final String subtitle;
  final String route;
  final IconData icon;
  final Color accentColor;
}
