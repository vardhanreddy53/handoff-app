import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/data/models/chat.dart';
import 'package:handoff/data/models/message.dart';

import '../../features/chat/chat_test_data.dart';
import '../../helpers.dart';

void main() {
  group('Chat (FR-36)', () {
    test('one chat per item and buyer', () {
      expect(Chat.idFor('item9', 'buyer3'), 'item9_buyer3');
    });

    test('is deleted 10 days after the later of move-out and move-in (US-8)', () {
      final moveOut = DateTime.utc(2026, 8, 31, 16);
      final moveIn = DateTime.utc(2026, 9, 2, 4);
      expect(Chat.computeDeleteAt(moveOut, moveIn), DateTime.utc(2026, 9, 12, 4));
      expect(Chat.computeDeleteAt(moveIn, moveOut), DateTime.utc(2026, 9, 12, 4));

      final days = Chat.computeDeleteAt(moveOut, moveIn).difference(moveIn).inDays;
      expect(days, inInclusiveRange(Chat.minDeleteDays, Chat.maxDeleteDays));
    });

    test('knows who is in it and who the other person is', () {
      final chat = testChat();
      expect(chat.isParticipant(chatBuyerId), isTrue);
      expect(chat.isParticipant('someone'), isFalse);
      expect(chat.otherId(chatBuyerId), chatSellerId);
      expect(chat.otherName(chatBuyerId), 'Maya Chandrasekaran');
      expect(chat.otherName(chatSellerId), 'Arjun R.');
      expect(chat.isSeller(chatSellerId), isTrue);
    });

    test("is unread until the other person's latest message is read", () {
      final chat = testChat(lastSenderId: chatSellerId);
      expect(chat.isUnreadFor(chatBuyerId), isTrue);
      expect(chat.isUnreadFor(chatSellerId), isFalse, reason: 'their own message');

      chat.markRead(chatBuyerId, testNow.add(const Duration(minutes: 1)));
      expect(chat.isUnreadFor(chatBuyerId), isFalse);
    });

    test("marking read never lands before the last message, even if this phone's clock is behind", () {
      final chat = testChat(lastSenderId: chatSellerId, lastMessageAt: testNow);
      chat.markRead(chatBuyerId, testNow.subtract(const Duration(minutes: 5)));
      expect(chat.readAt[chatBuyerId], testNow);
      expect(chat.isUnreadFor(chatBuyerId), isFalse);
    });

    test('a new message becomes the preview, and the sender has read it', () {
      final chat = testChat();
      expect(chat.hasMessages, isFalse);
      chat.recordMessage(testMessage('m1', senderId: chatSellerId, text: 'Yes,\n  still here.'));
      expect(chat.hasMessages, isTrue);
      expect(chat.lastMessagePreview, 'Yes, still here.');
      expect(chat.lastSenderId, chatSellerId);
      expect(chat.isUnreadFor(chatSellerId), isFalse);
      expect(chat.isUnreadFor(chatBuyerId), isTrue);
    });

    test('Share my number keeps the phone and email for the other person only', () {
      final chat = testChat();
      chat.shareMyNumber(chatBuyerId, phone: '617-555-0100', email: 'arjun.r@northeastern.edu', now: testNow);
      expect(chat.hasShared(chatBuyerId), isTrue);
      expect(chat.hasShared(chatSellerId), isFalse);
      expect(chat.contactOf(chatBuyerId)?.phone, '617-555-0100');
      expect(() => chat.shareMyNumber('someone', phone: null, email: 'x', now: testNow), throwsStateError);
    });

    test('expires at its deletion time', () {
      final chat = testChat(deleteAt: testNow);
      expect(chat.isExpired(testNow.subtract(const Duration(seconds: 1))), isFalse);
      expect(chat.isExpired(testNow), isTrue);
    });

    test('round-trips through a map', () {
      final chat = testChat(lastSenderId: chatSellerId, readAt: {chatBuyerId: testNow})
        ..shareMyNumber(chatSellerId, phone: null, email: 'maya@northeastern.edu', now: testNow);
      final copy = Chat.fromMap(chat.id, chat.toMap());
      expect(copy.toMap(), chat.toMap());
      expect(copy.contactOf(chatSellerId)?.email, 'maya@northeastern.edu');
      expect(copy.readAt[chatBuyerId], testNow);
    });

    test('bad stored data reads as empty instead of crashing', () {
      final chat = Chat.fromMap('c', {'sharedContacts': 'oops', 'readAt': {'u1': 'not a date'}});
      expect(chat.sharedContacts, isEmpty);
      expect(chat.readAt, isEmpty);
      expect(chat.hasMessages, isFalse);
    });
  });

  group('Message (FR-36)', () {
    test('preview is one line and short', () {
      expect(testMessage('m', text: 'Hi\nthere').preview, 'Hi there');
      final long = testMessage('m', text: 'a' * 200).preview;
      expect(long.length, Message.previewLength);
      expect(long.endsWith('…'), isTrue);
    });

    test('round-trips through a map, with the chat id from the path', () {
      final message = Message(
        id: 'm1',
        chatId: 'c1',
        senderId: 'u1',
        text: 'Shared their number.',
        kind: MessageKind.contactShared,
        sentAt: testNow,
      );
      final copy = Message.fromMap('m1', 'c1', message.toMap());
      expect(copy.toMap(), message.toMap());
      expect(copy.chatId, 'c1');
      expect(copy.isContactShared, isTrue);
      expect(MessageKind.fromName('nonsense'), MessageKind.text);
    });
  });
}
