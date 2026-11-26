import 'package:handoff/data/models/chat.dart';
import 'package:handoff/data/models/message.dart';

import '../../helpers.dart';

const chatBuyerId = 'u1';
const chatSellerId = 'seller';

/// Arjun (the test user, `u1`) asking Maya (`seller`) about her bed frame.
/// With [lastSenderId], the chat has a last message at [lastMessageAt] (default [testNow]).
Chat testChat({
  String id = 'i9_u1',
  String buyerId = chatBuyerId,
  String sellerId = chatSellerId,
  String? lastSenderId,
  DateTime? lastMessageAt,
  String preview = 'Is the bed frame still available?',
  DateTime? deleteAt,
  Map<String, SharedContact>? shared,
  Map<String, DateTime>? readAt,
}) =>
    Chat(
      id: id,
      itemId: 'i9',
      sellerId: sellerId,
      buyerId: buyerId,
      itemTitle: 'Full-size bed frame',
      sellerName: 'Maya Chandrasekaran',
      buyerName: 'Arjun R.',
      deleteAt: deleteAt ?? DateTime.utc(2026, 9, 11, 16),
      createdAt: testNow,
      sharedContacts: shared,
      lastMessagePreview: lastSenderId == null ? null : preview,
      lastMessageAt: lastSenderId == null ? null : lastMessageAt ?? testNow,
      lastSenderId: lastSenderId,
      readAt: readAt,
    );

Message testMessage(String id, {String senderId = chatBuyerId, String text = 'Hi!', int minutes = 0}) => Message(
      id: id,
      chatId: 'i9_u1',
      senderId: senderId,
      text: text,
      sentAt: testNow.add(Duration(minutes: minutes)),
    );
