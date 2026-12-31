import 'package:flutter/material.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/shared/widgets/social_image.dart';

/// One to four photos in a tidy block. Tap one to see it full screen, or
/// double-tap to like.
class PhotoGrid extends StatelessWidget {
  const PhotoGrid(this.urls, {this.onDoubleTap, super.key});

  final List<String> urls;
  final VoidCallback? onDoubleTap;

  @override
  Widget build(BuildContext context) {
    if (urls.isEmpty) {
      return const SizedBox.shrink();
    }
    Widget tile(int i) => Semantics(
      button: true,
      label: 'Photo ${i + 1} of ${urls.length}',
      child: GestureDetector(
        onTap: () => showPhotoViewer(context, urls, initial: i),
        onDoubleTap: onDoubleTap,
        child: SizedBox.expand(child: SocialImage(urls[i])),
      ),
    );
    Widget pair(int a, int b, Axis axis) => Flex(
      direction: axis,
      children: <Widget>[
        Expanded(child: tile(a)),
        const SizedBox.square(dimension: 3),
        Expanded(child: tile(b)),
      ],
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: AspectRatio(
        aspectRatio: urls.length == 1 ? 4 / 3 : 3 / 2,
        child: switch (urls.length) {
          1 => tile(0),
          2 => pair(0, 1, Axis.horizontal),
          3 => Row(
            children: <Widget>[
              Expanded(child: tile(0)),
              const SizedBox(width: 3),
              Expanded(child: pair(1, 2, Axis.vertical)),
            ],
          ),
          _ => Row(
            children: <Widget>[
              Expanded(child: pair(0, 2, Axis.vertical)),
              const SizedBox(width: 3),
              Expanded(child: pair(1, 3, Axis.vertical)),
            ],
          ),
        },
      ),
    );
  }
}

/// Full-screen, zoomable photos with swipe between them.
Future<void> showPhotoViewer(
  BuildContext context,
  List<String> urls, {
  int initial = 0,
}) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black,
    useSafeArea: false,
    builder: (BuildContext context) => Material(
      color: Colors.black,
      child: Stack(
        children: <Widget>[
          PageView.builder(
            controller: PageController(initialPage: initial),
            itemCount: urls.length,
            itemBuilder: (_, int i) => InteractiveViewer(
              maxScale: 4,
              child: Center(child: SocialImage(urls[i], fit: BoxFit.contain)),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topRight,
              child: IconButton(
                tooltip: 'Close photo',
                color: Colors.white,
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
