// Pure model regression checks; also runnable without the Flutter engine:
// dart --enable-asserts run test/timeline_receipts_test.dart
import '../lib/chat/models.dart';

const input = <Map<String, dynamic>>[
  {'type': 'text', 'text': 'Same message'},
];
Map<String, dynamic> user(
  String id, {
  String? receipt,
  List<Map<String, dynamic>> content = input,
}) => {
  'id': id,
  'type': 'userMessage',
  'content': content,
  if (receipt != null) 'clientUserMessageId': receipt,
};
void echo(Timeline t, Map<String, dynamic> item, {String turn = 'native'}) =>
    t.addTurns([
      {
        'id': turn,
        'status': 'completed',
        'items': [item],
      },
    ]);
void check(bool value, String name) {
  if (!value) throw StateError(name);
}

void main() {
  final early = Timeline()..showMessage('local:a', input);
  echo(early, user('server', receipt: 'a'));
  early.acceptMessage('local:a', 'wrong-turn');
  check(
    early.entries.length == 1 && early.entries.containsKey('server'),
    'echo before acknowledgement',
  );

  final late = Timeline()
    ..showMessage('local:b', input)
    ..acceptMessage('local:b', '');
  final refreshed = Timeline();
  echo(refreshed, user('late', receipt: 'b'));
  refreshed.keepLocalMessages(late);
  check(
    refreshed.entries.length == 1,
    'empty turn acknowledgement reconciles after history refresh',
  );

  final repeated = Timeline()
    ..showMessage('local:first', input)
    ..showMessage('local:second', input);
  repeated.acceptMessage('local:first', 'native');
  repeated.acceptMessage('local:second', 'native');
  echo(repeated, user('second', receipt: 'second'));
  check(
    repeated.entries.containsKey('local:first') &&
        !repeated.entries.containsKey('local:second'),
    'exact receipt beats same signature',
  );
  echo(repeated, user('first', receipt: 'first'));
  check(
    repeated.entries.length == 2,
    'identical intentional messages remain distinct',
  );

  final photo = Timeline()
    ..showMessage('local:photo', [
      {'type': 'localImage', 'path': '/uploads/image.jpg'},
    ]);
  echo(photo, user('image', receipt: 'photo'));
  check(
    photo.entries.length == 1,
    'image receipt matches despite transformed native envelope',
  );

  final unrelated = Timeline()
    ..showMessage('local:x', input)
    ..acceptMessage('local:x', 'native');
  unrelated.addTurns([
    {
      'id': 'native',
      'items': [
        {'id': 'cmd', 'type': 'commandExecution', 'command': 'pwd'},
      ],
    },
  ]);
  echo(unrelated, user('other', receipt: 'other'));
  check(
    unrelated.entries.containsKey('local:x'),
    'unrelated command or other receipt does not remove pending input',
  );

  final legacy = Timeline()
    ..showMessage('local:l', input)
    ..acceptMessage('local:l', 'native');
  echo(legacy, user('legacy'));
  check(
    legacy.entries.length == 1,
    'legacy same-turn signature matching remains supported',
  );
  print('6 timeline receipt regressions passed');
}
