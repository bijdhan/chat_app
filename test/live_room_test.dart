import 'dart:convert';

import 'package:chat_app/live_room.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets('Invitation opens join without entering the room automatically', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: LiveRoom('Sam', invitation: 'abcde12345')),
    );
    expect(find.text('Join room'), findsOneWidget);
    expect(find.text('ABCDE12345'), findsOneWidget);
  });
  testWidgets('A friend plays, votes, chats and leaves on a phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final actions = <String>[];
    final state = <String, dynamic>{
      'title': 'Tea',
      'people': ['Sam', 'Ben'],
      'code': '1234567890',
      'token': 'session',
      'board': List.filled(9, ''),
      'turn': 'X',
      'result': '',
      'seats': [null, 'Ben'],
      'messages': [],
      'chain': [],
      'revision': 0,
      'round': 0,
      'choices': ['Tea', 'Coffee'],
      'counts': [0, 0],
    };
    final client = MockClient((req) async {
      expect(req.url.path, useCloud ? '/rest/v1/rpc/hangout_play' : '/room');
      if (useCloud) {
        expect(req.headers['apikey'], startsWith('sb_publishable_'));
      } else {
        expect(req.headers.containsKey('apikey'), isFalse);
      }
      final decoded = jsonDecode(req.body);
      final data = useCloud ? decoded['payload'] : decoded;
      actions.add(data['action'] as String);
      switch (data['action']) {
        case 'word':
          expect(data['revision'], 0);
          state['chain'] = [
            {'name': 'Sam', 'word': data['word']},
          ];
          state['revision'] = 1;
        case 'sit':
          state['seats'] = ['Sam', 'Ben'];
        case 'move':
          state['board'][data['index']] = 'X';
          state['turn'] = 'O';
        case 'vote':
          state['vote'] = data['index'];
          state['counts'] = [0, 1];
        case 'say':
          state['messages'] = [
            {'name': 'Sam', 'body': data['body']},
          ];
      }
      return http.Response(jsonEncode(state), 200);
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push(
                ctx,
                MaterialPageRoute<void>(
                  builder: (_) => LiveRoom('Sam', clientFactory: () => client),
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tap(find.text('Open'));
    await tester.enterText(find.byType(TextField), 'Tea');
    await tester.pump();
    await tap(find.text('Create room'));
    await tap(find.text('Take a seat'));
    expect(find.text('Your turn'), findsOneWidget);
    tester.view.physicalSize = const Size(1280, 800);
    await tester.pumpAndSettle();
    expect(find.text('Room chat'), findsOneWidget);
    expect(
      tester.getCenter(find.text('Room chat')).dx,
      greaterThan(tester.getCenter(find.text('Your turn')).dx),
    );
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();
    await tap(find.bySemanticsLabel('Square 1 '));
    expect(find.text('Ben to play'), findsOneWidget);
    await tap(find.byTooltip('Choose activity'));
    await tap(find.text('This or That'));
    await tap(find.text('Coffee'));
    await tester.enterText(find.byType(TextField), 'Great move');
    await tap(find.byTooltip('Send'));
    expect(find.text('Great move'), findsOneWidget);
    await tap(find.byTooltip('Choose activity'));
    await tap(find.text('Word Chain'));
    await tester.enterText(find.widgetWithText(TextField, 'First word'), 'ant');
    await tap(find.byTooltip('Play word'));
    expect(find.text('A friend plays next with T.'), findsOneWidget);
    expect(find.text('Great move'), findsOneWidget);
    await tap(find.byTooltip('Choose activity'));
    await tap(find.text('Chat only'));
    expect(find.text('Great move'), findsOneWidget);
    await tap(find.text('Leave'));
    expect(
      actions,
      containsAllInOrder([
        'create',
        'sit',
        'move',
        'vote',
        'say',
        'word',
        'leave',
      ]),
    );
  });
}
