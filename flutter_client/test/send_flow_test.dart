import 'dart:async';

import 'package:codexremote_flutter/chat/controller.dart';
import 'package:codexremote_flutter/chat/models.dart';
import 'package:codexremote_flutter/transport.dart';
import 'package:flutter_test/flutter_test.dart';

class SendController extends ChatController {
  final requests = <(String, Json)>[];
  final reply = Completer<Json>();

  @override
  Future<Json> call(String method, [Json params = const {}]) {
    requests.add((method, params));
    if (method == 'thread/read') {
      return Future.value({
        'thread': {
          'id': params['threadId'],
          'status': {'type': active ? 'active' : 'idle'},
        },
      });
    }
    if (method == 'turn/start' || method == 'turn/steer') return reply.future;
    throw StateError('Unexpected RPC: $method');
  }
}

void main() {
  test(
    'send shows the draft immediately and deduplicates its server echo',
    () async {
      final controller = SendController()
        ..connected = true
        ..selected = {'id': 'chat'}
        ..draft = 'Hello';
      addTearDown(controller.dispose);
      final sending = controller.send();
      expect(controller.timeline.entries.values.single.text, 'Hello');
      expect(
        controller.timeline.entries.values.single.raw['deliveryStatus'],
        'Sending…',
      );
      expect(controller.draft, isEmpty);

      controller.timeline.apply('item/completed', {
        'turnId': 'expected',
        'item': {
          'id': 'real',
          'type': 'userMessage',
          'content': [
            {'type': 'text', 'text': 'Hello', 'textElements': []},
          ],
        },
      });
      controller.reply.complete({
        'turn': {'id': 'expected', 'status': 'inProgress'},
      });
      await sending;
      expect(controller.timeline.entries.values.single.id, 'real');
    },
  );

  test(
    'steer uses only the expected turn and restores a rejected draft',
    () async {
      final controller = SendController()
        ..connected = true
        ..selected = {'id': 'chat'}
        ..timeline = (Timeline()..active = 'running')
        ..draft = 'Direction';
      addTearDown(controller.dispose);
      final steering = controller.send(steer: true);
      expect(controller.requests.single.$1, 'turn/steer');
      expect(controller.requests.single.$2.keys, [
        'threadId',
        'expectedTurnId',
        'input',
      ]);
      expect(controller.requests.single.$2['expectedTurnId'], 'running');
      controller.reply.completeError(
        const BridgeRpcException(-32602, 'Turn changed'),
      );
      await steering;
      expect(controller.draft, 'Direction');
      expect(controller.notice, 'Turn changed');
      expect(controller.timeline.entries, isEmpty);
    },
  );
}
