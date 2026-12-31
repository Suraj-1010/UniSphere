import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:unisphere/core/constants/app_routes.dart';

/// Post text where `#hashtags` open a search for that tag.
class RichPostText extends StatefulWidget {
  const RichPostText(this.text, {this.style, this.maxLines, super.key});

  final String text;
  final TextStyle? style;
  final int? maxLines;

  @override
  State<RichPostText> createState() => _RichPostTextState();
}

class _RichPostTextState extends State<RichPostText> {
  static final RegExp _tag = RegExp(
    r'(?<![\w&/])#[\p{L}\p{N}_]{2,40}',
    unicode: true,
  );

  final List<TapGestureRecognizer> _recognizers = <TapGestureRecognizer>[];

  void _clear() {
    for (final TapGestureRecognizer r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  @override
  void dispose() {
    _clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _clear();
    final TextStyle tagStyle = TextStyle(
      color: Theme.of(context).colorScheme.primary,
      fontWeight: FontWeight.w600,
    );
    final List<InlineSpan> spans = <InlineSpan>[];
    widget.text.splitMapJoin(
      _tag,
      onMatch: (Match m) {
        final String tag = m[0]!;
        final TapGestureRecognizer tap = TapGestureRecognizer()
          ..onTap = () => context.push(AppRoutes.searchPath(tag));
        _recognizers.add(tap);
        spans.add(TextSpan(text: tag, style: tagStyle, recognizer: tap));
        return '';
      },
      onNonMatch: (String s) {
        if (s.isNotEmpty) {
          spans.add(TextSpan(text: s));
        }
        return '';
      },
    );
    return Text.rich(
      TextSpan(children: spans),
      style: widget.style,
      maxLines: widget.maxLines,
      overflow: widget.maxLines == null ? null : TextOverflow.ellipsis,
    );
  }
}
