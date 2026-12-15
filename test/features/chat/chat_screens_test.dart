import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:handoff/core/theme/app_theme.dart';
import 'package:handoff/data/models/chat.dart';
import 'package:handoff/data/models/message.dart';
import 'package:handoff/data/models/user.dart';
import 'package:handoff/features/auth/controllers/auth_controller.dart';
import 'package:handoff/features/chat/controllers/chat_controller.dart';
import 'package:handoff/features/chat/controllers/chat_list_controller.dart';
import 'package:handoff/features/chat/screens/chat_list_screen.dart';
import 'package:handoff/features/chat/screens/chat_screen.dart';
import 'package:handoff/services/chat_service.dart';
import 'package:mockito/mockito.dart';
import 'package:provider/provider.dart';

import '../../helpers.dart';
import '../../mocks.dart';
import 'chat_test_data.dart';

void main() {
  late MockChatService chats;
  late MockAuthService authService;
  late StreamController<User?> users;
  late AuthController auth;
  late StreamController<Chat?> chatStream;
  late StreamController<List<Message>> messageStream;

  setUp(() {
    chats = MockChatService();
    authService = MockAuthService();
    users = StreamController<User?>();
    when(authService.authChanges()).thenAnswer((_) => users.stream);
    auth = AuthController(authService);
    users.add(testUser(phone: '617-555-0100'));
    chatStream = StreamController<Chat?>.broadcast();
    messageStream = StreamController<List<Message>>.broadcast();
    when(chats.now()).thenReturn(testNow);
    when(chats.watchChat('i9_u1')).thenAnswer((_) => chatStream.stream);
    when(chats.watchMessages('i9_u1')).thenAnswer((_) => messageStream.stream);
  });

  tearDown(() async {
    auth.dispose();
    await users.close();
    await chatStream.close();
    await messageStream.close();
  });

  group('ChatScreen (US-8)', () {
    Future<void> pumpChat(WidgetTester tester, {Chat? chat, List<Message>? messages}) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: auth),
            ChangeNotifierProvider(create: (_) => ChatController(chats, chatId: 'i9_u1', userId: chatBuyerId)),
          ],
          child: MaterialApp(theme: AppTheme.light, home: const ChatScreen()),
        ),
      );
      chatStream.add(chat ?? testChat());
      messageStream.add(messages ?? const []);
      await tester.pumpAndSettle();
    }

    testWidgets('shows who, which item, and the deletion date at the top', (tester) async {
      await pumpChat(tester);

      expect(find.text('Maya Chandrasekaran'), findsOneWidget);
      expect(find.text('Full-size bed frame'), findsOneWidget);
      expect(find.text('This chat is deleted on Sep 11.'), findsOneWidget);
      expect(find.text('Phone numbers and emails stay hidden.'), findsOneWidget);
      expect(find.textContaining('Say hi to Maya'), findsOneWidget);
    });

    testWidgets('shows messages on each side, and the share note in the middle', (tester) async {
      await pumpChat(tester, messages: [
        testMessage('m1', text: 'Is the bed frame still available?'),
        testMessage('m2', senderId: chatSellerId, text: 'Yes! Come see it tonight.', minutes: 2),
        Message(
          id: 'm3',
          chatId: 'i9_u1',
          senderId: chatSellerId,
          text: 'Maya shared their number.',
          kind: MessageKind.contactShared,
          sentAt: testNow.add(const Duration(minutes: 3)),
        ),
      ]);

      final mine = tester.getCenter(find.text('Is the bed frame still available?'));
      final theirs = tester.getCenter(find.text('Yes! Come see it tonight.'));
      expect(mine.dx, greaterThan(theirs.dx), reason: 'my messages sit on the right');
      expect(find.text('Maya shared their number.'), findsOneWidget);
      expect(find.text('Thu, Aug 20'), findsOneWidget, reason: 'one date line for the day');
    });

    testWidgets('sends what was typed and clears the box', (tester) async {
      final chat = testChat();
      await pumpChat(tester, chat: chat);

      final send = find.widgetWithIcon(IconButton, Icons.send);
      expect(tester.widget<IconButton>(send).onPressed, isNull, reason: 'nothing typed yet');
      await tester.enterText(find.byType(TextField), 'Can I pick it up Friday?');
      await tester.pump();
      await tester.tap(send);
      await tester.pumpAndSettle();

      verify(chats.send(chat, senderId: chatBuyerId, text: 'Can I pick it up Friday?'));
      expect(find.text('Can I pick it up Friday?'), findsNothing);
    });

    testWidgets('Share my number says exactly what is shared, then shares it (FR-36)', (tester) async {
      final chat = testChat();
      await pumpChat(tester, chat: chat);

      await tester.tap(find.text('Share my number'));
      await tester.pumpAndSettle();
      expect(find.text('Share with Maya?'), findsOneWidget);
      expect(find.textContaining('617-555-0100'), findsOneWidget);
      expect(find.textContaining('arjun.r@northeastern.edu'), findsOneWidget);

      await tester.tap(find.text('Share'));
      await tester.pumpAndSettle();
      verify(chats.shareMyNumber(chat, any));
      expect(find.text('Maya can now see your contact details.'), findsOneWidget);
    });

    testWidgets("cancelling Share my number shares nothing", (tester) async {
      await pumpChat(tester);
      await tester.tap(find.text('Share my number'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      verifyNever(chats.shareMyNumber(any, any));
    });

    testWidgets("shows the other person's contact once shared", (tester) async {
      await pumpChat(
        tester,
        chat: testChat(shared: {
          chatSellerId: SharedContact(phone: '617-555-0101', email: 'maya@northeastern.edu', sharedAt: testNow),
          chatBuyerId: SharedContact(phone: '617-555-0100', email: 'arjun.r@northeastern.edu', sharedAt: testNow),
        }),
      );
      expect(find.text("Maya's contact"), findsOneWidget);
      expect(find.text('617-555-0101'), findsOneWidget);
      expect(find.text('maya@northeastern.edu'), findsOneWidget);
      expect(find.text('You shared your contact details.'), findsOneWidget);
      expect(find.text('Share my number'), findsNothing);
    });

    testWidgets('each contact line is one link a screen reader can read, and long-press copies it (NFR-6)',
        (tester) async {
      final copied = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copied.add((call.arguments as Map)['text'] as String);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      final semantics = tester.ensureSemantics();
      await pumpChat(
        tester,
        chat: testChat(shared: {
          chatSellerId: SharedContact(phone: '617-555-0101', email: 'maya@northeastern.edu', sharedAt: testNow),
        }),
      );

      expect(
        tester.getSemantics(find.bySemanticsLabel('617-555-0101')),
        isSemantics(label: '617-555-0101', isLink: true, hasTapAction: true, hasLongPressAction: true),
      );
      await tester.longPress(find.text('617-555-0101'));
      await tester.pump();
      expect(copied, ['617-555-0101']);
      expect(find.text('Copied.'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('an ended chat can be read but not written in', (tester) async {
      await pumpChat(tester, chat: testChat(deleteAt: testNow), messages: [testMessage('m1')]);
      expect(find.text('This chat has ended and is being deleted.'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('says so when the chat was deleted', (tester) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: auth),
            ChangeNotifierProvider(create: (_) => ChatController(chats, chatId: 'i9_u1', userId: chatBuyerId)),
          ],
          child: MaterialApp(theme: AppTheme.light, home: const ChatScreen()),
        ),
      );
      chatStream.add(null);
      await tester.pumpAndSettle();
      expect(find.text('This chat was deleted.'), findsOneWidget);
    });
  });

  group('ChatListScreen', () {
    Future<void> pumpList(WidgetTester tester, List<Chat> list, {String userId = chatBuyerId, bool forItem = false}) async {
      when(chats.watchMine(userId)).thenAnswer((_) => Stream.value(list));
      when(chats.watchForItem('i9', sellerId: userId)).thenAnswer((_) => Stream.value(list));
      final router = GoRouter(routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => ChangeNotifierProvider(
            create: (_) => ChatListController(chats, userId: userId, itemId: forItem ? 'i9' : null),
            child: ChatListScreen(forItem: forItem),
          ),
        ),
        GoRoute(path: '/chat/:id', builder: (_, s) => Text('chat ${s.pathParameters['id']}')),
      ]);
      await tester.pumpWidget(
        Provider<ChatService>.value(value: chats, child: MaterialApp.router(theme: AppTheme.light, routerConfig: router)),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('shows each chat with the other person, the item, and the last message', (tester) async {
      await pumpList(tester, [
        testChat(lastSenderId: chatSellerId, preview: 'Yes, still here.'),
        testChat(id: 'i8_u1', lastSenderId: chatBuyerId, preview: 'Thanks!'),
      ]);

      expect(find.text('Chats'), findsOneWidget);
      expect(find.text('Maya Chandrasekaran'), findsNWidgets(2));
      expect(find.text('Full-size bed frame'), findsNWidgets(2));
      expect(find.text('Yes, still here.'), findsOneWidget);
      expect(find.text('You: Thanks!'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Unread')), findsOneWidget);
    });

    testWidgets('the seller sees the buyer and "About your" the item', (tester) async {
      await pumpList(tester, [testChat(lastSenderId: chatBuyerId)], userId: chatSellerId);
      expect(find.text('Arjun R.'), findsOneWidget);
      expect(find.text('About your Full-size bed frame'), findsOneWidget);
    });

    testWidgets('tapping a chat opens it', (tester) async {
      await pumpList(tester, [testChat(lastSenderId: chatSellerId)]);
      await tester.tap(find.text('Maya Chandrasekaran'));
      await tester.pumpAndSettle();
      expect(find.text('chat i9_u1'), findsOneWidget);
    });

    testWidgets('empty lists say what to do', (tester) async {
      await pumpList(tester, const []);
      expect(find.textContaining('No chats yet'), findsOneWidget);
    });

    testWidgets("an item's chats", (tester) async {
      await pumpList(tester, const [], userId: chatSellerId, forItem: true);
      expect(find.text('Chats on this item'), findsOneWidget);
      expect(find.text('No one has messaged about this item yet.'), findsOneWidget);
    });
  });
}
