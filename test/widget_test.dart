import 'package:chat_app/main.dart';
import 'package:chat_app/store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Local conversations survive reload and ignore blank messages',
    () async {
      final prefs = LocalStorage();
      final store = HangoutStore(prefs)..name = 'Sam';
      final chat = store.create('Test', group: false);
      expect(store.send(chat, '  '), isFalse);
      expect(store.send(chat, '  Hello  '), isTrue);
      await store.save();

      final restored = HangoutStore(prefs);
      expect(restored.name, 'Sam');
      expect(restored.threads.first.messages.single['body'], 'Hello');
      expect(restored.threads.first.matches('HELLO'), isTrue);
      expect(
        () => restored.create(' test ', group: false),
        throwsArgumentError,
      );
    },
  );

  testWidgets('Create a profile, search and write a message', (tester) async {
    final store = HangoutStore(LocalStorage());
    await tester.pumpWidget(HangoutApp(store));
    await tester.tap(find.text('Chats'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Practice chats'));
    await tester.tap(find.text('Practice chats'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Sam');
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'football');
    await tester.pumpAndSettle();
    expect(find.text('Anu'), findsNothing);
    await tester.tap(find.text('Rahul'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Count me in');
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();
    expect(store.threads.first.messages.last['body'], 'Count me in');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Count me in'), findsOneWidget);
  });

  testWidgets('Live lobby switches between create and join', (tester) async {
    final store = HangoutStore(LocalStorage())..name = 'Sam';
    await tester.pumpWidget(HangoutApp(store));
    await tester.tap(find.text('Start a room'));
    await tester.pumpAndSettle();
    expect(find.text('Create room'), findsOneWidget);
    await tester.tap(find.text('Join'));
    await tester.pumpAndSettle();
    expect(find.text('Join room'), findsOneWidget);
    expect(find.text('10-character code'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Start a room'), findsOneWidget);
  });

  testWidgets('Join and leave a hangout', (tester) async {
    final store = HangoutStore(LocalStorage())..name = 'Sam';
    await tester.pumpWidget(HangoutApp(store));
    await tester.tap(find.text('Chats'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Practice chats'));
    await tester.tap(find.text('Practice chats'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hangouts'));
    await tester.pumpAndSettle();
    final team = store.threads.firstWhere((t) => t.group);
    await tester.tap(find.text(team.title));
    await tester.pumpAndSettle();
    expect(team.joined, isTrue);
    await tester.tap(find.text('Leave'));
    await tester.pumpAndSettle();
    expect(team.joined, isFalse);
  });

  testWidgets('New guest can join by code from a narrow phone', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 660);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = HangoutStore(LocalStorage());
    await tester.pumpWidget(HangoutApp(store));
    expect(find.byType(TextField), findsNothing);
    await tester.ensureVisible(find.text('Join with code'));
    await tester.tap(find.text('Join with code'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Sam');
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('10-character code'), findsOneWidget);
    expect(store.name, 'Sam');
  });
  testWidgets('Game tiles open the selected activity on a wide screen', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1366, 768);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = HangoutStore(LocalStorage())
      ..name = 'Ada'
      ..dark = true;
    await tester.pumpWidget(HangoutApp(store));
    for (final game in ['Word Chain', 'This or That', 'Tic-tac-toe']) {
      await tester.ensureVisible(find.text(game));
      await tester.tap(find.text(game));
      await tester.pumpAndSettle();
      expect(find.text(game), findsOneWidget);
      expect(find.text('Create room'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('Chats opens a live chat room without a board', (tester) async {
    final store = HangoutStore(LocalStorage())..name = 'Ada';
    await tester.pumpWidget(HangoutApp(store));
    await tester.tap(find.text('Chats'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start a chat'));
    await tester.pumpAndSettle();
    expect(find.text('Room chat'), findsOneWidget);
    expect(find.text('Create room'), findsOneWidget);
    expect(find.text('Tic-tac-toe'), findsNothing);
  });
}
