import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';

/// Google Sign-In and platform-aware Apple Sign-In buttons.
class SocialAuthButtons extends StatelessWidget {
  const SocialAuthButtons({
    required this.isLoading,
    required this.onGooglePressed,
    required this.onApplePressed,
    super.key,
  });

  final bool isLoading;
  final VoidCallback onGooglePressed;
  final VoidCallback onApplePressed;

  bool get _supportsAppleSignIn =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Expanded(child: Divider()),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: Text('or continue with', style: textTheme.bodySmall),
            ),
            const Expanded(child: Divider()),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        UniSphereButton(
          label: 'Continue with Google',
          icon: Icons.g_mobiledata_rounded,
          variant: UniSphereButtonVariant.outlined,
          expand: true,
          onPressed: isLoading ? null : onGooglePressed,
        ),
        if (_supportsAppleSignIn) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          UniSphereButton(
            label: 'Continue with Apple',
            icon: Icons.apple_rounded,
            variant: UniSphereButtonVariant.outlined,
            expand: true,
            onPressed: isLoading ? null : onApplePressed,
          ),
        ],
      ],
    );
  }
}
