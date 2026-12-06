import 'package:flutter/painting.dart';
import 'package:re_highlight/languages/bash.dart';
import 'package:re_highlight/languages/c.dart';
import 'package:re_highlight/languages/cpp.dart';
import 'package:re_highlight/languages/csharp.dart';
import 'package:re_highlight/languages/css.dart';
import 'package:re_highlight/languages/dart.dart';
import 'package:re_highlight/languages/diff.dart';
import 'package:re_highlight/languages/dockerfile.dart';
import 'package:re_highlight/languages/go.dart';
import 'package:re_highlight/languages/ini.dart';
import 'package:re_highlight/languages/java.dart';
import 'package:re_highlight/languages/javascript.dart';
import 'package:re_highlight/languages/json.dart';
import 'package:re_highlight/languages/kotlin.dart';
import 'package:re_highlight/languages/markdown.dart';
import 'package:re_highlight/languages/php.dart';
import 'package:re_highlight/languages/powershell.dart';
import 'package:re_highlight/languages/python.dart';
import 'package:re_highlight/languages/ruby.dart';
import 'package:re_highlight/languages/rust.dart';
import 'package:re_highlight/languages/sql.dart';
import 'package:re_highlight/languages/swift.dart';
import 'package:re_highlight/languages/typescript.dart';
import 'package:re_highlight/languages/xml.dart';
import 'package:re_highlight/languages/yaml.dart';
import 'package:re_highlight/re_highlight.dart';

final _highlighter = Highlight()
  ..registerLanguages({
    'bash': langBash,
    'c': langC,
    'cpp': langCpp,
    'csharp': langCsharp,
    'css': langCss,
    'dart': langDart,
    'diff': langDiff,
    'dockerfile': langDockerfile,
    'go': langGo,
    'ini': langIni,
    'java': langJava,
    'javascript': langJavascript,
    'json': langJson,
    'kotlin': langKotlin,
    'markdown': langMarkdown,
    'php': langPhp,
    'powershell': langPowershell,
    'python': langPython,
    'ruby': langRuby,
    'rust': langRust,
    'sql': langSql,
    'swift': langSwift,
    'typescript': langTypescript,
    'xml': langXml,
    'yaml': langYaml,
  });

// Highlight.js emits dotted scopes (e.g. title.function) for identifiers.
const _keyword = TextStyle(color: Color(0xffc992ea));
const _function = TextStyle(color: Color(0xff82aaff));
const _type = TextStyle(color: Color(0xffffcb6b));
const _string = TextStyle(color: Color(0xffc3e88d));
const _literal = TextStyle(color: Color(0xfff78c6c));
const _operator = TextStyle(color: Color(0xff80d8ff));
const _tag = TextStyle(color: Color(0xfff57373));
const _comment = TextStyle(
  color: Color(0xff9aa6aa),
  fontStyle: FontStyle.italic,
);
const _styles = <String, TextStyle>{
  'keyword': _keyword,
  'meta': _keyword,
  'doctag': _keyword,
  'title.function': _function,
  'title': _function,
  'built_in': _function,
  'type': _type,
  'title.class': _type,
  'class': _type,
  'selector-class': _type,
  'string': _string,
  'symbol': _string,
  'addition': _string,
  'literal': _literal,
  'number': _literal,
  'attr': _literal,
  'attribute': _literal,
  'operator': _operator,
  'regexp': _operator,
  'punctuation': _operator,
  'template-variable': _operator,
  'subst': _operator,
  'name': _tag,
  'tag': _tag,
  'selector-tag': _tag,
  'deletion': _tag,
  'property': _tag,
  'variable.language': _tag,
  'selector-id': _tag,
  'comment': _comment,
  'quote': _comment,
  'section': _function,
};

// Append spans in one pass so token-rich blocks are cheap to construct.
class _CodeTokens implements HighlightRenderer {
  final spans = <TextSpan>[];
  final _stack = <TextStyle?>[];

  @override
  void openNode(DataNode node) {
    final scope = node.scope;
    _stack.add(
      _styles[scope] ?? _styles[scope?.split('.').first] ?? _stack.lastOrNull,
    );
  }

  @override
  void closeNode(DataNode node) => _stack.removeLast();

  @override
  void addText(String text) =>
      spans.add(TextSpan(text: text, style: _stack.lastOrNull));
}

TextSpan highlightCode(String source, String language) {
  final grammar = switch (language) {
    'shell' || 'zsh' => 'bash',
    _ => language,
  };
  if (_highlighter.getLanguage(grammar) == null) return TextSpan(text: source);
  final renderer = _CodeTokens();
  _highlighter.highlight(code: source, language: grammar).render(renderer);
  return TextSpan(children: renderer.spans);
}
