import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/core/errors/app_exception.dart';
import 'package:handoff/data/models/chat.dart';
import 'package:handoff/data/models/handoff.dart';
import 'package:handoff/data/models/item.dart';
import 'package:handoff/data/models/message.dart';
import 'package:handoff/services/chat_service.dart';
import 'package:mockito/mockito.dart';

import '../features/chat/chat_test_data.dart';
import '../helpers.dart';
import '../mocks.dart';

void main() {
  late MockChatRepository repo;
  late MockHandoffRepository handoffs;
  late ChatService service;

  setUp(() {
    repo = MockChatRepository();
    handoffs = MockHandoffRepository();
    service = ChatService(chats: repo, handoffs: handoffs, clock: () => testNow);
    when(repo.createIfMissing(any)).thenAnswer((i) async => i.positionalArguments.first as Chat);
  });

  /// Maya's listed bed frame (`i1`, sold by `seller`), expiring at her move-out on Aug 31.
  Item listedItem() => testItem(sellerId: 'seller', published: true);

  group('startAsBuyer (US-8)', () {
    setUp(() {
      when(handoffs.findActiveAtAddress('u2', testAddressId, HandoffRole.movingIn))
          .thenAnswer((_) async => testHandoff(id: 'h-u2', userId: 'u2', role: HandoffRole.movingIn, moveDate: DateTime.utc(2026, 9, 2, 4)));
    });

    test('starts the chat with the item, both names, and a deletion date', () async {
      final id = await service.startAsBuyer(item: listedItem(), buyerId: 'u2', buyerName: 'Arjun R.', sellerName: 'Maya C.');

      expect(id, 'i1_u2');
      final chat = verify(repo.createIfMissing(captureAny)).captured.single as Chat;
      expect(chat.itemId, 'i1');
      expect(chat.sellerId, 'seller');
      expect(chat.buyerId, 'u2');
      expect(chat.sellerName, 'Maya C.');
      expect(chat.buyerName, 'Arjun R.');
      expect(chat.itemTitle, listedItem().title);
      expect(chat.requestId, isNull);
      // Move-in on Sep 2 is after move-out on Aug 31, so 10 days after Sep 2.
      expect(chat.deleteAt, DateTime.utc(2026, 9, 12, 4));
      expect(chat.hasMessages, isFalse);
    });

    test('returns the chat that already exists', () async {
      final existing = testChat(id: 'i1_u2', lastSenderId: 'u2');
      when(repo.createIfMissing(any)).thenAnswer((_) async => existing);
      expect(await service.startAsBuyer(item: listedItem(), buyerId: 'u2', buyerName: 'A', sellerName: 'M'), 'i1_u2');
    });

    test("can't message yourself, and needs a move-in at the address", () async {
      await expectLater(
        service.startAsBuyer(item: listedItem(), buyerId: 'seller', buyerName: 'M', sellerName: 'M'),
        throwsA(isA<AppException>()),
      );
      await expectLater(
        service.startAsBuyer(item: listedItem(), buyerId: 'u3', buyerName: 'P', sellerName: 'M'),
        throwsA(isA<AppException>().having((e) => e.message, 'message', contains('moving into'))),
      );
      verifyNever(repo.createIfMissing(any));
    });
  });

  group('startAsSeller (FR-16)', () {
    test('starts the chat from a request, using the buyer\'s move-in from it', () async {
      final request = testRequest(buyerId: 'u2');
      final id = await service.startAsSeller(
        request: request,
        sellerMoveOut: DateTime.utc(2026, 8, 31, 22),
        sellerId: 'u1',
        sellerName: 'Maya C.',
      );

      expect(id, 'i1_u2');
      final chat = verify(repo.createIfMissing(captureAny)).captured.single as Chat;
      expect(chat.requestId, 'r1');
      expect(chat.buyerName, 'Arjun R.');
      expect(chat.itemTitle, 'Full-size bed frame');
      // Move-in Sep 1 is after move-out Aug 31.
      expect(chat.deleteAt, DateTime.utc(2026, 9, 11, 16));
    });

    test('only the seller of the item', () async {
      await expectLater(
        service.startAsSeller(request: testRequest(), sellerMoveOut: testNow, sellerId: 'u9', sellerName: 'X'),
        throwsA(isA<AppException>()),
      );
    });
  });

  group('send', () {
    test('saves the message and updates the chat preview together', () async {
      final chat = testChat();
      await service.send(chat, senderId: chatBuyerId, text: '  Is it still available?  ');

      final captured = verify(repo.addMessage(chat, captureAny)).captured.single as Message;
      expect(captured.text, 'Is it still available?');
      expect(captured.senderId, chatBuyerId);
      expect(captured.sentAt, testNow);
      expect(chat.lastMessagePreview, 'Is it still available?');
      expect(chat.lastSenderId, chatBuyerId);
    });

    test('refuses empty, too long, outsiders, and ended chats', () async {
      Future<void> expectRefused(Future<void> f) => expectLater(f, throwsA(isA<AppException>()));
      await expectRefused(service.send(testChat(), senderId: chatBuyerId, text: '   '));
      await expectRefused(service.send(testChat(), senderId: chatBuyerId, text: 'a' * (Message.maxLength + 1)));
      await expectRefused(service.send(testChat(), senderId: 'someone', text: 'Hi'));
      await expectRefused(service.send(testChat(deleteAt: testNow), senderId: chatBuyerId, text: 'Hi'));
      verifyNever(repo.addMessage(any, any));
    });
  });

  group('shareMyNumber (FR-36)', () {
    test('shares the phone and email once, with a note in the chat', () async {
      final chat = testChat();
      final user = testUser(phone: '617-555-0100');
      await service.shareMyNumber(chat, user);

      final notice = verify(repo.shareContact(chat, 'u1', captureAny)).captured.single as Message;
      expect(notice.isContactShared, isTrue);
      expect(notice.text, 'Arjun shared their number.');
      expect(chat.contactOf('u1')?.phone, '617-555-0100');
      expect(chat.contactOf('u1')?.email, 'arjun.r@northeastern.edu');

      await service.shareMyNumber(chat, user);
      verifyNever(repo.shareContact(any, any, any));
    });

    test('without a phone number, it shares the email', () async {
      final chat = testChat();
      await service.shareMyNumber(chat, testUser());
      final notice = verify(repo.shareContact(chat, 'u1', captureAny)).captured.single as Message;
      expect(notice.text, 'Arjun shared their email.');
      expect(chat.contactOf('u1')?.phone, isNull);
    });
  });

  group('markRead', () {
    test('saves only when something is unread', () async {
      final unread = testChat(lastSenderId: chatSellerId);
      await service.markRead(unread, chatBuyerId);
      verify(repo.saveReadAt(unread, chatBuyerId)).called(1);
      expect(unread.isUnreadFor(chatBuyerId), isFalse);

      await service.markRead(unread, chatBuyerId);
      await service.markRead(testChat(lastSenderId: chatBuyerId), chatBuyerId);
      verifyNoMoreInteractions(repo);
    });
  });

  group('lists', () {
    test("watchMine merges the user's chats as buyer and seller, newest first, skipping empty and ended ones",
        () async {
      final buying = StreamController<List<Chat>>();
      final selling = StreamController<List<Chat>>();
      when(repo.watchForBuyer('u1')).thenAnswer((_) => buying.stream);
      when(repo.watchForSeller('u1')).thenAnswer((_) => selling.stream);

      final results = <List<String>>[];
      final sub = service.watchMine('u1').listen((chats) => results.add([for (final c in chats) c.id]));

      buying.add([
        testChat(id: 'old', lastSenderId: 'seller', lastMessageAt: testNow.subtract(const Duration(hours: 2))),
        testChat(id: 'empty'),
        testChat(id: 'ended', lastSenderId: 'seller', deleteAt: testNow),
      ]);
      await pumpEventQueue();
      expect(results, isEmpty, reason: 'waits for both lists');

      selling.add([testChat(id: 'new', buyerId: 'u5', sellerId: 'u1', lastSenderId: 'u5')]);
      await pumpEventQueue();
      expect(results.last, ['new', 'old']);

      await sub.cancel();
      await buying.close();
      await selling.close();
    });

    test("watchForItem lists the seller's chats on one item", () async {
      when(repo.watchForItem('i9', sellerId: 'seller'))
          .thenAnswer((_) => Stream.value([testChat(lastSenderId: 'u1'), testChat(id: 'quiet')]));
      final chats = await service.watchForItem('i9', sellerId: 'seller').first;
      expect([for (final c in chats) c.id], ['i9_u1']);
    });
  });
}
