import 'package:codexremote_flutter/chat/controller.dart';
import 'package:codexremote_flutter/chat/models.dart';
import 'package:codexremote_flutter/transport.dart';
import 'package:codexremote_flutter/ui/requests.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const blocking = <String, dynamic>{
  'requestId': 'question-request',
  'method': 'item/tool/requestUserInput',
  'params': {
    'questions': [
      {
        'id': 'format',
        'header': 'Export',
        'question': 'Which format?',
        'options': [
          {'label': 'PNG', 'description': 'Preserve transparency'},
          {'label': 'JPEG', 'description': 'Smaller photo file'},
        ],
      },
      {'id': 'key', 'question': 'Enter the key', 'isSecret': true},
    ],
  },
};

class RecordingQuestionController extends ChatController {
  final responses = <Json>[];
  final replies = <String>[];
  bool failFirstAnswer = false;
  bool hasBlockingQuestion = false;
  String? answeredId;

  @override
  Future<bool> respond(Json request, Json result) async {
    expect(request['requestId'], blocking['requestId']);
    responses.add(result);
    if (failFirstAnswer && responses.length == 1) {
      show('The connection was interrupted.');
      return false;
    }
    return true;
  }

  @override
  List<Json> get pending => hasBlockingQuestion ? [blocking] : [];

  @override
  bool hasAnsweredAsyncQuestion(Entry item) => answeredId == item.id;

  @override
  Future<void> answerAsyncQuestion(Entry item, String reply) async {
    replies.add(reply);
    answeredId = item.id;
    notifyListeners();
  }
}

void main() {
  void sizePhone(WidgetTester tester) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
  }

  testWidgets(
    'blocking questions keep selected and secret answers after a failed submit',
    (tester) async {
      sizePhone(tester);
      final session = RecordingQuestionController()
        ..connected = true
        ..hasBlockingQuestion = true
        ..failFirstAnswer = true;
      addTearDown(session.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RequestCard(session: session, request: blocking),
          ),
        ),
      );
      await tester.tap(find.text('Answer questions'));
      await tester.pumpAndSettle();
      expect(find.text('Preserve transparency'), findsOneWidget);
      final send = find.widgetWithText(FilledButton, 'Send answer');
      expect(tester.widget<FilledButton>(send).onPressed, isNull);
      await tester.tap(find.text('PNG'));
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(send).onPressed, isNull);

      final input = find.byType(TextField);
      expect(tester.widget<TextField>(input).obscureText, isTrue);
      await tester.enterText(input, 'example key');
      await tester.pumpAndSettle();
      await tester.tap(send);
      await tester.pumpAndSettle();
      expect(find.text('The connection was interrupted.'), findsOneWidget);
      expect(tester.widget<TextField>(input).controller!.text, 'example key');
      expect(find.text('Answer Codex'), findsOneWidget);

      await tester.tap(send);
      await tester.pumpAndSettle();
      expect(session.responses, [
        {
          'answers': {
            'format': {
              'answers': ['PNG'],
            },
            'key': {
              'answers': ['example key'],
            },
          },
        },
        {
          'answers': {
            'format': {
              'answers': ['PNG'],
            },
            'key': {
              'answers': ['example key'],
            },
          },
        },
      ]);
      expect(find.text('Answer Codex'), findsNothing);
    },
  );

  testWidgets('async options can be answered with a custom value', (
    tester,
  ) async {
    sizePhone(tester);
    final session = RecordingQuestionController()
      ..connected = true
      ..selected = {'id': 'chat'}
      ..draft = 'Keep this draft';
    addTearDown(session.dispose);
    final entry = Entry({
      'id': 'question',
      'type': 'agentMessage',
      'delivery': 'async',
      'questions': [
        {
          'title': 'Which output?',
          'options': ['SVG', 'PNG'],
        },
      ],
    }, 'turn');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: session,
            builder: (_, _) =>
                AsyncQuestionAction(session: session, entry: entry),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Answer questions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Write your own answer'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'PDF');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send answer'));
    await tester.pumpAndSettle();
    expect(session.replies, ['Which output?\nPDF']);
    expect(session.draft, 'Keep this draft');
    expect(find.text('Answer sent'), findsOneWidget);
  });
}
