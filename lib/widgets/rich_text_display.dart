import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import '../screens/profile_screen.dart';
import '../screens/hashtag_posts_screen.dart';

class RichTextDisplay extends StatelessWidget {
  final String text;
  final TextStyle? textStyle;
  final int? maxLines;
  final TextOverflow? overflow;

  const RichTextDisplay({
    Key? key,
    required this.text,
    this.textStyle,
    this.maxLines,
    this.overflow,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final defaultStyle = textStyle ?? TextStyle(fontSize: 15, height: 1.5);

    return RichText(
      maxLines: maxLines,
      overflow: overflow ?? TextOverflow.clip,
      text: TextSpan(
        style: defaultStyle.copyWith(color: theme.colorScheme.onSurface),
        children: _buildTextSpans(context),
      ),
    );
  }

  List<TextSpan> _buildTextSpans(BuildContext context) {
    final theme = Theme.of(context);
    final List<TextSpan> spans = [];
    
    // Regex to match hashtags, mentions, and URLs
    final pattern = RegExp(
      r'(#[a-zA-Z0-9_]+)|(@[a-zA-Z0-9._@]+)|(https?://[^\s]+)',
      caseSensitive: false,
    );

    int lastMatchEnd = 0;

    for (final match in pattern.allMatches(text)) {
      // Add text before match
      if (match.start > lastMatchEnd) {
        spans.add(TextSpan(
          text: text.substring(lastMatchEnd, match.start),
        ));
      }

      final matchText = match.group(0)!;

      if (matchText.startsWith('#')) {
        // Hashtag
        spans.add(TextSpan(
          text: matchText,
          style: TextStyle(
            color: Colors.blue.shade600,
            fontWeight: FontWeight.w600,
          ),
          recognizer: TapGestureRecognizer()
            ..onTap = () => _onHashtagTap(context, matchText.substring(1)),
        ));
      } else if (matchText.startsWith('@')) {
        // Mention
        spans.add(TextSpan(
          text: matchText,
          style: TextStyle(
            color: Colors.blue.shade600,
            fontWeight: FontWeight.w600,
          ),
          recognizer: TapGestureRecognizer()
            ..onTap = () => _onMentionTap(context, matchText.substring(1)),
        ));
      } else {
        // URL
        spans.add(TextSpan(
          text: matchText,
          style: TextStyle(
            color: Colors.blue.shade600,
            decoration: TextDecoration.underline,
          ),
          recognizer: TapGestureRecognizer()
            ..onTap = () => _onUrlTap(context, matchText),
        ));
      }

      lastMatchEnd = match.end;
    }

    // Add remaining text
    if (lastMatchEnd < text.length) {
      spans.add(TextSpan(
        text: text.substring(lastMatchEnd),
      ));
    }

    return spans;
  }

  void _onHashtagTap(BuildContext context, String hashtag) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => HashtagPostsScreen(hashtag: hashtag),
      ),
    );
  }

  void _onMentionTap(BuildContext context, String mention) {
    // TODO: Implement user lookup by username/email
    // For now, show a message
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('View profile: @$mention')),
    );
  }

  void _onUrlTap(BuildContext context, String url) {
    // TODO: Implement URL opening
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Open URL: $url')),
    );
  }
}