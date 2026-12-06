import 'package:codexremote_flutter/chat/controller.dart';
import 'package:codexremote_flutter/chat/models.dart';
import 'package:codexremote_flutter/ui/workspace.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('touch history scroll, latest button and send follow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final session = ChatController()
      ..connected = true
      ..selected = {'id': 'thread'};
    addTearDown(session.dispose);
    void append(String id, String message) {
      session.timeline.entries[id] = Entry({
        'id': id,
        'type': 'agentMessage',
        'text': message,
      }, id);
    }

    for (var index = 0; index < 60; index++) {
      append('message-$index', 'Answer $index');
    }
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.android),
        home: ListenableBuilder(
          listenable: session,
          builder: (context, _) => Workspace(session: session),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final history = find.byKey(const ValueKey('thread'));
    final latestButton = find.byTooltip('Go to latest message');
    final position = tester
        .state<ScrollableState>(
          find.descendant(of: history, matching: find.byType(Scrollable)).first,
        )
        .position;
    expect(latestButton, findsNothing);

    // Start the touch drag on the reply's selectable text.
    await tester.drag(find.text('Answer 59'), const Offset(0, 270));
    await tester.pumpAndSettle();
    expect(position.extentBefore, greaterThan(72));
    expect(latestButton, findsOneWidget);

    final visible = find.text('Answer 53').hitTestable();
    expect(visible, findsOneWidget);
    final oldY = tester.getCenter(visible).dy;
    for (var index = 0; index < 15; index++) {
      append('incoming-$index', 'Incoming $index\n' * (index % 3 + 1));
    }
    append('incoming', 'New answer');
    session.show(null);
    await tester.pumpAndSettle();
    expect(tester.getCenter(visible).dy, closeTo(oldY, 2));

    await tester.tap(latestButton);
    await tester.pumpAndSettle();
    expect(position.extentBefore, closeTo(0, 1));
    expect(find.text('New answer').hitTestable(), findsOneWidget);

    await tester.drag(find.text('New answer'), const Offset(0, 270));
    await tester.pumpAndSettle();
    expect(position.extentBefore, greaterThan(72));
    session.sendVersion++;
    session.show(null);
    await tester.pumpAndSettle();
    expect(position.extentBefore, closeTo(0, 1));
  });

  testWidgets(
    'a swipe begun on the loader carries through the first history page',
    (tester) async {
      final session = ChatController()
        ..selected = {'id': 'loading'}
        ..reading = true;
      addTearDown(session.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: ListenableBuilder(
            listenable: session,
            builder: (context, _) => Workspace(session: session),
          ),
        ),
      );
      final touch = await tester.startGesture(
        tester.getCenter(find.byType(CircularProgressIndicator).first),
      );
      for (var index = 0; index < 32; index++) {
        session.timeline.entries['$index'] = Entry({
          'id': '$index',
          'type': 'agentMessage',
          'text': 'Reply $index',
        }, 'turn');
      }
      session.reading = false;
      session.show(null);
      await tester.pump();
      final list = find.byKey(const ValueKey('loading'));
      final position = tester
          .state<ScrollableState>(
            find.descendant(of: list, matching: find.byType(Scrollable)).first,
          )
          .position;
      final before = position.pixels;
      await touch.moveBy(const Offset(2, 60));
      await tester.pump();
      expect(position.pixels, greaterThan(before + 25));
      await touch.up();
    },
  );

  testWidgets(
    'first short swipe survives streaming and older history arriving',
    (tester) async {
      final session = ChatController()
        ..selected = {'id': 'live'}
        ..reading = true;
      addTearDown(session.dispose);
      void delta() {
        session.timeline.apply('item/agentMessage/delta', {
          'itemId': 'reply',
          'turnId': 'turn',
          'delta': 'An incoming line.\n',
        });
        session.show(null);
      }

      for (var index = 0; index < 12; index++) {
        session.timeline.entries['$index'] = Entry({
          'id': '$index',
          'type': 'agentMessage',
          'text': 'Answer $index',
        }, 'older');
      }
      delta();
      await tester.pumpWidget(
        MaterialApp(
          home: ListenableBuilder(
            listenable: session,
            builder: (context, _) => Workspace(session: session),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final marker = find.text('Answer 11');
      final touch = await tester.startGesture(tester.getCenter(marker));
      final initial = tester.getCenter(marker).dy;
      delta();
      await tester.pump();
      expect(tester.getCenter(marker).dy, closeTo(initial, 1));
      await touch.moveBy(const Offset(1, 38));
      await tester.pump(const Duration(milliseconds: 100));
      final dragged = tester.getCenter(marker).dy;
      expect(dragged, greaterThan(initial + 18));
      final page = {
        'old': Entry({
          'id': 'old',
          'type': 'agentMessage',
          'text': 'Previous page',
        }, 'older'),
        ...session.timeline.entries,
      };
      session.timeline.entries
        ..clear()
        ..addAll(page);
      session.reading = false;
      delta();
      await tester.pump();
      expect(tester.getCenter(marker).dy, closeTo(dragged, 1));
      await touch.up();
      await tester.pumpAndSettle();
      final released = tester.getCenter(marker).dy;
      delta();
      await tester.pumpAndSettle();
      expect(tester.getCenter(marker).dy, closeTo(released, 1));
      await tester.tap(find.byTooltip('Go to latest message'));
      await tester.pumpAndSettle();
      delta();
      await tester.pumpAndSettle();
      final position = tester
          .state<ScrollableState>(
            find
                .descendant(
                  of: find.byKey(const ValueKey('live')),
                  matching: find.byType(Scrollable),
                )
                .first,
          )
          .position;
      expect(position.extentBefore, closeTo(0, 1));
    },
  );
}
