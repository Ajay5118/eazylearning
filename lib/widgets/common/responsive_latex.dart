import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';

/// Scales LaTeX down to fit [maxWidth] and avoids horizontal clipping.
class ResponsiveLatex extends StatelessWidget {
  const ResponsiveLatex({
    super.key,
    required this.latex,
    this.maxWidth,
    this.fontSize = 36,
    this.mathStyle = MathStyle.display,
  });

  final String latex;
  final double? maxWidth;
  final double fontSize;
  final MathStyle mathStyle;

  static const _color = Colors.white;

  @override
  Widget build(BuildContext context) {
    final width = maxWidth ??
        MediaQuery.sizeOf(context).width - 48; // StepFrame horizontal padding.

    final style = TextStyle(
      fontSize: fontSize,
      color: _color,
      fontWeight: FontWeight.w600,
    );

    Widget tex;
    try {
      tex = Math.tex(
        latex,
        mathStyle: mathStyle,
        textStyle: style,
        onErrorFallback: (err) => _fallback(latex, style, err.message),
      );
    } catch (e) {
      tex = _fallback(latex, style, e.toString());
    }

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: width),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.center,
        child: tex,
      ),
    );
  }

  Widget _fallback(String raw, TextStyle style, String message) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          raw,
          textAlign: TextAlign.center,
          style: style.copyWith(fontSize: fontSize * 0.78),
        ),
        if (message.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                color: Colors.white.withValues(alpha: 0.45),
              ),
            ),
          ),
      ],
    );
  }
}
