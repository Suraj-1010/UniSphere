import 'package:flutter/material.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/utils/responsive_layout.dart';

/// A bottom sheet on phones and a centred dialog on larger screens.
Future<T?> showAdaptiveSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  double maxWidth = 560,
}) {
  final double width = MediaQueryData.fromView(View.of(context)).size.width;
  if (width < ResponsiveLayout.compactMaxWidth) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: builder,
    );
  }
  return showDialog<T>(
    context: context,
    builder: (BuildContext dialogContext) => Dialog(
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: maxWidth,
          maxHeight: MediaQuery.sizeOf(dialogContext).height * 0.88,
        ),
        child: Padding(
          padding: const EdgeInsets.only(top: AppSpacing.lg),
          child: builder(dialogContext),
        ),
      ),
    ),
  );
}

/// Standard scrolling body for [showAdaptiveSheet]: a title, an optional line
/// of help, content, and room for the keyboard.
class SheetBody extends StatelessWidget {
  const SheetBody({
    required this.title,
    required this.children,
    this.description,
    super.key,
  });

  final String title;
  final String? description;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.lg + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(title, style: text.headlineSmall),
            if (description != null) ...<Widget>[
              const SizedBox(height: AppSpacing.xxs),
              Text(description!, style: text.bodyMedium),
            ],
            const SizedBox(height: AppSpacing.md),
            ...children,
          ],
        ),
      ),
    );
  }
}
