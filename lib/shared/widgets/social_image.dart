import 'dart:convert';

import 'package:flutter/material.dart';

/// Shows an uploaded photo, whether it lives on the server or, offline, inside
/// a `data:` URI.
class SocialImage extends StatelessWidget {
  const SocialImage(
    this.url, {
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.semanticLabel = 'Photo',
    super.key,
  });

  final String url;
  final BoxFit fit;
  final double? width;
  final double? height;
  final String semanticLabel;

  static ImageProvider<Object> providerFor(String url) {
    if (url.startsWith('data:image')) {
      return MemoryImage(base64Decode(url.substring(url.indexOf(',') + 1)));
    }
    return NetworkImage(url);
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Image(
      image: providerFor(url),
      fit: fit,
      width: width,
      height: height,
      gaplessPlayback: true,
      semanticLabel: semanticLabel,
      errorBuilder: (_, _, _) => Container(
        width: width,
        height: height,
        constraints: const BoxConstraints(minHeight: 80),
        color: scheme.surfaceContainerHighest,
        alignment: Alignment.center,
        child: Icon(
          Icons.broken_image_outlined,
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
