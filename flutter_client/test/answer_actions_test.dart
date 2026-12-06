import 'package:codexremote_flutter/chat/controller.dart';
import 'package:codexremote_flutter/chat/models.dart';
import 'package:codexremote_flutter/ui/workspace.dart';
import 'package:codexremote_flutter/ui/code_highlighter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a finished answer highlights code and copies its markdown', (
    tester,
  ) async {
    const answer = 'Example\n\n```python\nreturn 42\n```';
    const item = {'id': 'answer', 'type': 'agentMessage', 'text': answer};
    String? copied;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = call.arguments['text'];
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    });
    final session = ChatController()
      ..selected = {'id': 't'}
      ..timeline = (Timeline()
        ..addTurns([
          {
            'id': 'turn',
            'status': 'completed',
            'items': [item],
          },
        ]));
    addTearDown(session.dispose);
    await tester.pumpWidget(MaterialApp(home: Workspace(session: session)));
    await tester.pumpAndSettle();

    final code = tester.widget<Text>(
      find.text('return 42\n', findRichText: false),
    );
    final highlighted = <Color>{};
    code.textSpan!.visitChildren((span) {
      final color = span.style?.color;
      if (color != null) highlighted.add(color);
      return true;
    });
    expect(highlighted.length, greaterThan(1));
    await tester.tap(find.text('Copy answer'));
    await tester.pumpAndSettle();
    expect(copied, answer);
    expect(find.text('Answer copied'), findsOneWidget);
  });

  test(
    'Material Dark tokens distinguish functions, types, keywords, strings and literals',
    () {
      const source =
          'class Box:\n    def label(self):\n        # preview\n        return "value", 42';
      final answer = highlightCode(source, 'py');
      expect(answer.toPlainText(), source);
      final styles = <String, TextStyle?>{
        for (final span in answer.children!.whereType<TextSpan>())
          span.text!: span.style,
      };
      expect(styles['Box']?.color, const Color(0xffffcb6b));
      expect(styles['label']?.color, const Color(0xff82aaff));
      expect(styles['return']?.color, const Color(0xffc992ea));
      expect(styles['"value"']?.color, const Color(0xffc3e88d));
      expect(styles['42']?.color, const Color(0xfff78c6c));
      expect(styles['# preview']?.fontStyle, FontStyle.italic);
      expect(highlightCode(source, 'unknown').toPlainText(), source);
    },
  );
}
