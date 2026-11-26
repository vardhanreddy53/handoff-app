import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/core/errors/app_exception.dart';
import 'package:handoff/data/models/chat.dart';
import 'package:handoff/data/models/message.dart';
import 'package:handoff/features/chat/controllers/chat_controller.dart';
import 'package:handoff/features/chat/controllers/chat_list_controller.dart';
import 'package:mockito/mockito.dart';

import '../../helpers.dart';
import '../../mocks.dart';
import 'chat_test_data.dart';

void main() {
  late MockChatService chats;
  late StreamController<Chat?> chatStream;
  late StreamController<List<Message>> messageStream;

  setUp(() {
    chats = MockChatService();
    chatStream = StreamController<Chat?>.broadcast();
    messageStream = StreamController<List<Message>>.broadcast();
    when(chats.now()).thenReturn(testNow);
    when(chats.watchChat('i9_u1')).thenAnswer((_) => chatStream.stream);
    when(chats.watchMessages('i9_u1')).thenAnswer((_) => messageStream.stream);
  });

  tearDown(() async {
    await chatStream.close();
    await messageStream.close();
  });

  group('ChatController', () {
    test('loads the chat and its messages, and marks it read', () async {
      final c = ChatController(chats, chatId: 'i9_u1', userId: chatBuyerId);
      expect(c.loading, isTrue);

      final chat = testChat(lastSenderId: chatSellerId);
      chatStream.add(chat);
      messageStream.add([testMessage('m1', senderId: chatSellerId, text: 'Yes, still here.')]);
      await pumpEventQueue();

      expect(c.loading, isFalse);
      expect(c.otherName, 'Maya Chandrasekaran');
      expect(c.otherFirstName, 'Maya');
      expect(c.isSeller, isFalse);
      expect(c.messages.single.text, 'Yes, still here.');
      verify(chats.markRead(chat, chatBuyerId));
      c.dispose();
    });

    test('is gone when the chat is deleted, or the user is not in it', () async {
      final c = ChatController(chats, chatId: 'i9_u1', userId: chatBuyerId);
      chatStream.add(null);
      await pumpEventQueue();
      expect(c.gone, isTrue);

      final stranger = ChatController(chats, chatId: 'i9_u1', userId: 'someone');
      chatStream.add(testChat());
      await pumpEventQueue();
      expect(stranger.gone, isTrue);

      final refused = ChatController(chats, chatId: 'i9_u1', userId: chatBuyerId);
      chatStream.addError(Exception('permission-denied'));
      await pumpEventQueue();
      expect(refused.gone, isTrue);

      c.dispose();
      stranger.dispose();
      refused.dispose();
    });

    test('sends, and shows why when it fails', () async {
      final c = ChatController(chats, chatId: 'i9_u1', userId: chatBuyerId);
      final chat = testChat();
      chatStream.add(chat);
      await pumpEventQueue();

      expect(await c.send('Hi Maya'), isTrue);
      verify(chats.send(chat, senderId: chatBuyerId, text: 'Hi Maya'));

      when(chats.send(any, senderId: anyNamed('senderId'), text: anyNamed('text')))
          .thenThrow(const AppException('Type a message first.', kind: AppErrorKind.validation));
      expect(await c.send(' '), isFalse);
      expect(c.error?.message, 'Type a message first.');
      c.dispose();
    });

    test("shows the other person's contact once they share it", () async {
      final c = ChatController(chats, chatId: 'i9_u1', userId: chatBuyerId);
      chatStream.add(testChat());
      await pumpEventQueue();
      expect(c.otherContact, isNull);
      expect(c.iShared, isFalse);

      chatStream.add(testChat(shared: {
        chatSellerId: SharedContact(phone: '617-555-0101', email: 'maya@northeastern.edu', sharedAt: testNow),
      }));
      await pumpEventQueue();
      expect(c.otherContact?.phone, '617-555-0101');
      c.dispose();
    });

    test('shares my number', () async {
      final c = ChatController(chats, chatId: 'i9_u1', userId: chatBuyerId);
      final chat = testChat();
      chatStream.add(chat);
      await pumpEventQueue();
      final user = testUser(phone: '617-555-0100');

      expect(await c.shareMyNumber(user), isTrue);
      verify(chats.shareMyNumber(chat, user));
      expect(c.sharing, isFalse);
      c.dispose();
    });

    test('ignores updates after it is disposed', () async {
      ChatController(chats, chatId: 'i9_u1', userId: chatBuyerId).dispose();
      chatStream.add(testChat());
      await pumpEventQueue();
    });
  });

  group('ChatListController', () {
    test('lists every chat, and counts the unread ones', () async {
      when(chats.watchMine(chatBuyerId)).thenAnswer((_) => Stream.value([
            testChat(id: 'a', lastSenderId: chatSellerId),
            testChat(id: 'b', lastSenderId: chatBuyerId),
          ]));
      final c = ChatListController(chats, userId: chatBuyerId);
      await pumpEventQueue();

      expect(c.loading, isFalse);
      expect(c.chats, hasLength(2));
      expect(c.unreadCount, 1);
      c.dispose();
    });

    test("with an item, lists only the seller's chats on it", () async {
      when(chats.watchForItem('i9', sellerId: chatSellerId))
          .thenAnswer((_) => Stream.value([testChat(lastSenderId: chatBuyerId)]));
      final c = ChatListController(chats, userId: chatSellerId, itemId: 'i9');
      await pumpEventQueue();
      expect(c.chats.single.id, 'i9_u1');
      verifyNever(chats.watchMine(any));
      c.dispose();
    });

    test('shows an error and recovers on retry (NFR-10)', () async {
      final stream = StreamController<List<Chat>>.broadcast();
      when(chats.watchMine(chatBuyerId)).thenAnswer((_) => stream.stream);
      final c = ChatListController(chats, userId: chatBuyerId);
      stream.addError(Exception('offline'));
      await pumpEventQueue();
      expect(c.error, isNotNull);

      c.retry();
      stream.add([testChat(lastSenderId: chatSellerId)]);
      await pumpEventQueue();
      expect(c.error, isNull);
      expect(c.chats, hasLength(1));
      c.dispose();
      await stream.close();
    });
  });
}
