import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:unisphere/core/utils/ui_feedback.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';

/// Lets the student choose up to [max] photos, shrinks them, stores them, and
/// returns their URLs. Problems are explained on screen.
Future<List<String>> pickAndStorePhotos(
  BuildContext context,
  WidgetRef ref, {
  int max = 1,
}) async {
  final List<String> urls = <String>[];
  await guardUi(context, () async {
    final ImagePicker picker = ImagePicker();
    final List<XFile> files = max == 1
        ? <XFile>[
            ?await picker.pickImage(
              source: ImageSource.gallery,
              maxWidth: 1280,
              maxHeight: 1280,
              imageQuality: 78,
            ),
          ]
        : await picker.pickMultiImage(
            maxWidth: 1280,
            maxHeight: 1280,
            imageQuality: 78,
          );
    for (final XFile file in files.take(max)) {
      final Uint8List bytes = await file.readAsBytes();
      urls.add(
        await ref
            .read(communityPostsProvider.notifier)
            .uploadPhoto(
              bytes,
              file.name.toLowerCase().endsWith('.png') ? 'png' : 'jpg',
            ),
      );
    }
  });
  return urls;
}
