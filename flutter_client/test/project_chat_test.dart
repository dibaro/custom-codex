import 'package:codexremote_flutter/chat/controller.dart';
import 'package:codexremote_flutter/transport.dart';
import 'package:flutter_test/flutter_test.dart';

class RecordingController extends ChatController {
  final requests = <(String, Json)>[];

  @override
  Future<Json> call(String method, [Json parameters = const {}]) async {
    requests.add((method, parameters));
    if (method == 'thread/start') {
      return {
        'thread': {'id': 'new-thread', 'projectId': parameters['projectId']},
      };
    }
    if (method == 'turn/start') {
      return {
        'turn': {'id': 'first-turn', 'status': 'inProgress'},
      };
    }
    if (method == 'thread/read' || method == 'thread/resume') {
      return {
        'model': 'host-model',
        'thread': {
          'id': parameters['threadId'],
          'status': {'type': method == 'thread/read' ? 'notLoaded' : 'idle'},
        },
      };
    }
    throw StateError('Unexpected call to $method');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final roots in [
    <String>['/workspace/repo'],
    <String>[],
  ]) {
    test(
      'first message assigns the project at thread creation with roots $roots',
      () async {
        final controller = RecordingController()
          ..connected = true
          ..projectId = 'project'
          ..projects = [
            {'id': 'project', 'name': 'Project', 'rootPaths': roots},
          ]
          ..capabilities = {'workspaceRoot': '/workspace'}
          ..draft = 'First message';
        addTearDown(controller.dispose);
        await controller.send();
        expect(controller.requests.map((r) => r.$1), [
          'thread/start',
          'turn/start',
        ]);
        expect(controller.requests.first.$2['projectId'], 'project');
        expect(
          controller.requests.first.$2['cwd'],
          roots.firstOrNull ?? '/workspace',
        );
        expect(controller.requests.last.$2['threadId'], 'new-thread');
        expect(controller.selected?['projectId'], 'project');
        expect(controller.notice, isNull);
      },
    );
  }

  test(
    'selected model, effort and access are sent to an existing chat',
    () async {
      final controller = RecordingController()
        ..connected = true
        ..selected = {'id': 'existing'}
        ..capabilities = {
          'accessModes': ['host', 'ask', 'read-only', 'full'],
        }
        ..models = [
          {
            'id': 'test-model',
            'supportedReasoningEfforts': [
              {'reasoningEffort': 'high'},
            ],
          },
        ]
        ..draft = 'Next message';
      addTearDown(controller.dispose);
      controller.chooseModel('test-model');
      controller.chooseEffort('high');
      controller.chooseAccess('full');
      await controller.send();
      expect(controller.requests.map((r) => r.$1), [
        'thread/read',
        'thread/resume',
        'turn/start',
      ]);
      expect(controller.requests[1].$2['accessMode'], 'full');
      expect(controller.requests.last.$2, containsPair('model', 'test-model'));
      expect(controller.requests.last.$2, containsPair('effort', 'high'));
      expect(controller.requests.last.$2, containsPair('accessMode', 'full'));

      controller.newChat();
      expect(controller.effectiveAccess, 'host');
      expect(controller.model, isEmpty);
      expect(controller.effort, isEmpty);
      controller.chooseAccess('full');
      controller.chooseMode('chat');
      expect(controller.effectiveAccess, 'read-only');
      controller.capabilities = {
        'accessModes': ['host', 'ask', 'read-only'],
      };
      controller.chooseMode('codex');
      expect(controller.effectiveAccess, 'host');
    },
  );
}
