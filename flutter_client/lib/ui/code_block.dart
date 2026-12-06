import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as markdown;

import 'code_highlighter.dart' deferred as syntax;

const codeSurface = Color(0xff212121);

late final _loadHighlighter = syntax.loadLibrary();
final _longLine = RegExp(r'^[^\n]{2049}', multiLine: true);

class CodeBlockBuilder extends MarkdownElementBuilder {
  @override
  Widget visitElementAfterWithContext(
    BuildContext context,
    markdown.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final code = element.children?.whereType<markdown.Element>().firstOrNull;
    final source = element.textContent;
    final tag = code?.attributes['class'] ?? '';
    final language = tag.startsWith('language-')
        ? tag.substring('language-'.length).toLowerCase()
        : '';
    const style = TextStyle(
      color: Color(0xffeeffff),
      fontFamily: 'monospace',
      fontSize: 13,
      height: 1.45,
    );
    // Keep unusually large blocks and minified code cheap to render.
    final highlight =
        language.isNotEmpty &&
        source.length <= 16 * 1024 &&
        !_longLine.hasMatch(source);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      primary: false,
      padding: const EdgeInsets.all(12),
      child: highlight
          ? _HighlightedCode(source: source, language: language, style: style)
          : Text(
              source,
              style: style,
              textDirection: TextDirection.ltr,
              softWrap: false,
            ),
    );
  }
}

class _HighlightedCode extends StatefulWidget {
  const _HighlightedCode({
    required this.source,
    required this.language,
    required this.style,
  });
  final String source, language;
  final TextStyle style;

  @override
  State<_HighlightedCode> createState() => _HighlightedCodeState();
}

class _HighlightedCodeState extends State<_HighlightedCode> {
  late Future<TextSpan> _span = _highlight(widget.source, widget.language);

  Future<TextSpan> _highlight(String source, String language) async {
    await _loadHighlighter;
    return syntax.highlightCode(source, language);
  }

  @override
  void didUpdateWidget(_HighlightedCode oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.source != oldWidget.source ||
        widget.language != oldWidget.language) {
      _span = _highlight(widget.source, widget.language);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<TextSpan>(
    future: _span,
    builder: (context, result) => Text.rich(
      result.connectionState == ConnectionState.done && result.hasData
          ? result.data!
          : TextSpan(text: widget.source),
      style: widget.style,
      textDirection: TextDirection.ltr,
      softWrap: false,
    ),
  );
}
