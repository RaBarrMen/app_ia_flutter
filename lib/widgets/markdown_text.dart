import 'package:flutter/material.dart';

class MarkdownText extends StatelessWidget {
  final String text;
  final Color color;

  const MarkdownText({super.key, required this.text, required this.color});

  static final _inline = RegExp(r'\*\*(.+?)\*\*|`([^`]+)`|\*(?!\s)(.+?)\*');
  static final _heading = RegExp(r'^(#{1,6})\s+(.*)$');
  static final _bullet = RegExp(r'^(\s*)[-*]\s+(.*)$');

  @override
  Widget build(BuildContext context) {
    final base = TextStyle(color: color, fontSize: 15, height: 1.35);
    final codeStyle = base.copyWith(
      fontFamily: 'monospace',
      fontSize: 13.5,
      backgroundColor: color.withValues(alpha: 0.12),
    );

    final spans = <InlineSpan>[];
    final lines = text.split('\n');
    bool inCode = false;

    for (var i = 0; i < lines.length; i++) {
      var line = lines[i];

      if (line.trim().startsWith('```')) {
        inCode = !inCode;
        continue;
      }
      if (inCode) {
        spans.add(TextSpan(text: line, style: codeStyle));
      } else {
        final h = _heading.firstMatch(line);
        final b = _bullet.firstMatch(line);
        if (h != null) {
          final size = 20.0 - h.group(1)!.length * 1.5;
          spans.addAll(_parseInline(h.group(2)!,
              base.copyWith(fontWeight: FontWeight.bold, fontSize: size), codeStyle));
        } else if (b != null) {
          spans.add(TextSpan(text: '${b.group(1)}• ', style: base));
          spans.addAll(_parseInline(b.group(2)!, base, codeStyle));
        } else {
          spans.addAll(_parseInline(line, base, codeStyle));
        }
      }
      if (i < lines.length - 1) spans.add(TextSpan(text: '\n', style: base));
    }

    return SelectableText.rich(TextSpan(children: spans, style: base));
  }

  List<InlineSpan> _parseInline(String line, TextStyle style, TextStyle code) {
    final result = <InlineSpan>[];
    var last = 0;
    for (final m in _inline.allMatches(line)) {
      if (m.start > last) {
        result.add(TextSpan(text: line.substring(last, m.start), style: style));
      }
      if (m.group(1) != null) {
        result.add(TextSpan(
            text: m.group(1), style: style.copyWith(fontWeight: FontWeight.bold)));
      } else if (m.group(2) != null) {
        result.add(TextSpan(text: m.group(2), style: code));
      } else if (m.group(3) != null) {
        result.add(TextSpan(
            text: m.group(3), style: style.copyWith(fontStyle: FontStyle.italic)));
      }
      last = m.end;
    }
    if (last < line.length) {
      result.add(TextSpan(text: line.substring(last), style: style));
    }
    return result;
  }
}