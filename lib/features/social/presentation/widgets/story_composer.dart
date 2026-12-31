import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/app/theme/app_typography.dart';
import 'package:unisphere/core/utils/ui_feedback.dart';
import 'package:unisphere/core/widgets/adaptive_sheet.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/features/social/presentation/providers/social_providers.dart';
import 'package:unisphere/features/social/presentation/widgets/ink_picker.dart';
import 'package:unisphere/shared/widgets/photo_picking.dart';
import 'package:unisphere/shared/widgets/social_image.dart';

Future<void> showStoryComposer(BuildContext context) => showAdaptiveSheet<void>(
  context,
  maxWidth: 440,
  builder: (_) => const _StoryComposer(),
);

class _StoryComposer extends ConsumerStatefulWidget {
  const _StoryComposer();

  @override
  ConsumerState<_StoryComposer> createState() => _StoryComposerState();
}

class _StoryComposerState extends ConsumerState<_StoryComposer> {
  final TextEditingController _text = TextEditingController();
  int _ink = 0;
  String? _photo;
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    setState(() => _busy = true);
    final List<String> urls = await pickAndStorePhotos(context, ref);
    if (mounted) {
      setState(() {
        _busy = false;
        _photo = urls.firstOrNull ?? _photo;
      });
    }
  }

  Future<void> _share() async {
    setState(() => _busy = true);
    final bool shared = await guardUi(
      context,
      () => ref
          .read(storiesProvider.notifier)
          .add(body: _text.text.trim(), ink: _ink, imageUrl: _photo),
    );
    if (!mounted) {
      return;
    }
    if (shared) {
      Navigator.of(context).pop();
    } else {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool hasContent = _text.text.trim().isNotEmpty || _photo != null;
    return SheetBody(
      title: 'New story',
      description: 'Visible to everyone on campus for 24 hours.',
      children: <Widget>[
        ClipRRect(
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          child: Container(
            height: 260,
            decoration: BoxDecoration(gradient: AppColors.storyGradient(_ink)),
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                if (_photo != null) ...<Widget>[
                  SocialImage(_photo!),
                  const ColoredBox(color: Color(0x66000000)),
                ],
                Center(
                  child: TextField(
                    controller: _text,
                    autofocus: true,
                    maxLength: 280,
                    maxLines: 6,
                    minLines: 1,
                    textAlign: TextAlign.center,
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (_) => setState(() {}),
                    cursorColor: Colors.white,
                    style: const TextStyle(
                      fontFamily: AppTypography.displayFamily,
                      fontSize: 24,
                      height: 1.25,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                    decoration: const InputDecoration(
                      hintText: 'What is happening?',
                      hintStyle: TextStyle(
                        fontFamily: AppTypography.displayFamily,
                        fontSize: 24,
                        color: Color(0xB3FFFFFF),
                      ),
                      counterText: '',
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: <Widget>[
            Expanded(
              child: _photo == null
                  ? InkPicker(
                      value: _ink,
                      onChanged: (int i) => setState(() => _ink = i),
                    )
                  : Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => setState(() => _photo = null),
                        child: const Text('Remove photo'),
                      ),
                    ),
            ),
            IconButton(
              tooltip: 'Add a photo',
              onPressed: _busy ? null : _pickPhoto,
              icon: const Icon(Icons.image_outlined),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        UniSphereButton(
          label: 'Share story',
          expand: true,
          isLoading: _busy,
          onPressed: hasContent ? _share : null,
        ),
      ],
    );
  }
}
