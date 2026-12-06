import 'dart:async';

import 'package:codexremote_flutter/chat/controller.dart';
import 'package:codexremote_flutter/transport.dart';
import 'package:codexremote_flutter/ui/theme.dart';
import 'package:codexremote_flutter/ui/workspace.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _SidebarBridge extends Fake implements Bridge {
  final history = Completer<Json>();
  final projects = Completer<Json>();
  final requests = <String>[];

  @override
  Future<Json> json(
    String method,
    String path, {
    Map<String, String>? query,
    Json? body,
    bool authenticating = false,
  }) {
    requests.add(path);
    if (path == '/v1/projects') return projects.future;
    expect(path, '/v1/history');
    expect(query, {'archived': 'false'});
    return history.future;
  }
}

class _SidebarSession extends ChatController {
  @override
  final _SidebarBridge bridge = _SidebarBridge();
}

void main() {
  testWidgets('a running chat uses a static ring with reduced motion', (
    tester,
  ) async {
    final session = ChatController()
      ..connected = true
      ..selected = {
        'id': 'live',
        'status': {'type': 'active'},
      };
    session.timeline.addTurns([
      {
        'id': 'turn',
        'status': 'inProgress',
        'items': [
          {'id': 'msg', 'type': 'agentMessage', 'text': 'Working'},
        ],
      },
    ]);
    addTearDown(session.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Workspace(session: session),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final ring = find.descendant(
      of: find.bySemanticsLabel('Chat running'),
      matching: find.byType(CircularProgressIndicator),
    );
    expect(tester.widget<CircularProgressIndicator>(ring).value, isNotNull);
  });
  for (final archived in [false, true]) {
    testWidgets(
      'pulling a short sidebar refreshes both lists (archived: $archived)',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final session = _SidebarSession()
          ..user = {'username': 'tester'}
          ..selected = {'id': 'open', 'name': 'Open conversation'}
          ..draft = 'Current draft'
          ..archived = archived
          ..chats = [
            {'id': 'old', 'name': 'Original chat', 'archived': archived},
          ];
        addTearDown(session.dispose);
        await tester.pumpWidget(
          MaterialApp(
            home: ListenableBuilder(
              listenable: session,
              builder: (_, _) => Workspace(session: session),
            ),
          ),
        );
        await tester.tap(find.byTooltip('Open navigation'));
        await tester.pumpAndSettle();
        await tester.dragFrom(
          tester.getCenter(find.text('Projects')),
          const Offset(0, 360),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 220));
        expect(
          session.bridge.requests,
          unorderedEquals(['/v1/history', '/v1/projects']),
        );
        session.bridge.history.complete({
          'data': [
            {'id': 'new', 'name': 'New chat from server'},
          ],
        });
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(RefreshProgressIndicator), findsOneWidget);
        session.bridge.projects.complete({
          'projects': [
            {'id': 'p', 'name': 'New project from server'},
          ],
        });
        await tester.pumpAndSettle();
        expect(find.byType(RefreshProgressIndicator), findsNothing);
        expect(find.text('New chat from server'), findsOneWidget);
        expect(find.text('New project from server'), findsOneWidget);
        expect(session.threadId, 'open');
        expect(session.draft, 'Current draft');
        if (archived) expect(session.chats.single['id'], 'old');
      },
    );
  }
  testWidgets(
    'phone opens the grouped library and navigates to a new conversation',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final session = ChatController()
        ..connected = true
        ..capabilities = {
          'accessModes': ['host', 'ask', 'read-only', 'full'],
        }
        ..models = [
          {
            'id': 'test-model',
            'displayName': 'Fixture model',
            'supportedReasoningEfforts': [
              {'reasoningEffort': 'xhigh'},
            ],
          },
        ]
        ..projects = [
          {'id': 'p', 'name': 'Project A'},
        ]
        ..chats = [
          {'id': 't', 'name': 'Saved conversation', 'projectId': 'p'},
        ];
      addTearDown(session.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: workspaceTheme(Brightness.dark),
          home: ListenableBuilder(
            listenable: session,
            builder: (_, _) => Workspace(session: session),
          ),
        ),
      );
      expect(find.text('Your workspace'), findsOneWidget);
      expect(find.text('Saved conversation'), findsNothing);
      await tester.tap(find.text('Project A'));
      await tester.pumpAndSettle();
      expect(find.text('Saved conversation'), findsOneWidget);

      await tester.tap(find.byTooltip('New chat'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Build something'));
      await tester.pumpAndSettle();
      expect(session.draft, 'Help me build ');
      expect(find.text('Help me build '), findsOneWidget);

      await tester.tap(find.byTooltip('Access: Keep current policy'));
      await tester.pumpAndSettle();
      expect(find.text('Chat settings'), findsOneWidget);
      await tester.tap(find.text('Model'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fixture model'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reasoning effort'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Extra high'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Access'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Full access'));
      await tester.pumpAndSettle();
      expect(session.model, 'test-model');
      expect(session.effort, 'xhigh');
      expect(session.effectiveAccess, 'full');
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Back to chats'));
      await tester.pumpAndSettle();
      expect(find.text('Your workspace'), findsOneWidget);
      await tester.tap(find.byTooltip('Open navigation'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('All projects'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('New project'), findsOneWidget);
      expect(find.text('Search projects'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
