import 'package:flutter/material.dart';
import 'package:flutter_html/flutter_html.dart';

/// Renders an HTML string with styling that matches the app's dark theme.
///
/// Drop-in replacement for [Text] wherever lesson content may contain
/// rich formatting (<b>, <i>, <ul>, <li>, <p>, etc.).
class HtmlContent extends StatelessWidget {
  const HtmlContent({
    super.key,
    required this.data,
    this.fontSize = 18.0,
    this.color,
  });

  final String data;
  final double fontSize;

  /// Defaults to white at 85% opacity to match the dark lesson background.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final textColor = color ?? Colors.white.withValues(alpha: 0.85);
    return Html(
      data: data,
      style: {
        'body': Style(
          color: textColor,
          fontSize: FontSize(fontSize),
          lineHeight: LineHeight(1.5),
          margin: Margins.zero,
          padding: HtmlPaddings.zero,
        ),
        'p': Style(
          margin: Margins.only(bottom: 8),
        ),
        'strong': Style(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
        'b': Style(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
        'em': Style(fontStyle: FontStyle.italic),
        'i': Style(fontStyle: FontStyle.italic),
        'ul': Style(
          margin: Margins.only(left: 8, top: 4, bottom: 4),
          padding: HtmlPaddings.zero,
        ),
        'ol': Style(
          margin: Margins.only(left: 8, top: 4, bottom: 4),
          padding: HtmlPaddings.zero,
        ),
        'li': Style(
          margin: Margins.only(bottom: 6),
          color: textColor,
        ),
        'code': Style(
          fontFamily: 'monospace',
          backgroundColor: Colors.white.withValues(alpha: 0.1),
          padding: HtmlPaddings.symmetric(horizontal: 4),
        ),
      },
    );
  }
}