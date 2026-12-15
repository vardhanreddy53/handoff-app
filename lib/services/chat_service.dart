import 'dart:async';

import '../core/errors/app_exception.dart';
import '../data/models/chat.dart';
import '../data/models/handoff.dart';
import '../data/models/item.dart';
import '../data/models/message.dart';
import '../data/models/request.dart';
import '../data/models/user.dart';
import '../data/repositories/chat_repository.dart';
import '../data/repositories/handoff_repository.dart';

/// Temporary chats between a buyer and a seller about one item (US-8, FR-36).
///
/// A buyer starts one from the item page, before or after sending a request.
/// A seller starts one from a request on their item. Either way there is one
/// chat per item and buyer. Phone numbers and emails stay hidden until a
/// person taps "Share my number". A scheduled Cloud Function deletes each chat
/// 10 days after the later of the seller's move-out and the buyer's move-in.
///
/// Push alerts for new messages come with NotificationService (FR-30, Sprint 4).
class ChatService {
  /// Creates the service with its repositories. [clock] sets the current time in tests.
  ChatService({required this._chats, required this._handoffs, DateTime Function()? clock})
      : _now = clock ?? (() => DateTime.now().toUtc());

  final ChatRepository _chats;
  final HandoffRepository _handoffs;
  final DateTime Function() _now;

  /// The current time in UTC, from the service's clock.
  DateTime now() => _now();

  /// The buyer taps "Message Maya" on the item page. Returns the chat id,
  /// starting the chat if this buyer hasn't messaged about the item before.
  Future<String> startAsBuyer({
    required Item item,
    required String buyerId,
    required String buyerName,
    required String sellerName,
  }) async {
    if (item.sellerId == buyerId) {
      throw const AppException("You can't message yourself about your own item.", kind: AppErrorKind.validation);
    }
    final handoff = await _handoffs.findActiveAtAddress(buyerId, item.addressId, HandoffRole.movingIn);
    if (handoff == null) {
      throw const AppException('Add the address you are moving into before messaging a seller.',
          kind: AppErrorKind.validation);
    }
    final chat = await _chats.createIfMissing(_newChat(
      itemId: item.id,
      sellerId: item.sellerId,
      buyerId: buyerId,
      itemTitle: item.title,
      itemPhotoUrl: item.coverUrl,
      sellerName: sellerName,
      buyerName: buyerName,
      deleteAt: Chat.computeDeleteAt(item.expiresAt, handoff.moveDate),
    ));
    return chat.id;
  }

  /// The seller taps "Message" on a request (FR-16). [sellerMoveOut] is the
  /// item's expiry, which is the seller's move-out.
  Future<String> startAsSeller({
    required Request request,
    required DateTime sellerMoveOut,
    required String sellerId,
    required String sellerName,
  }) async {
    if (request.sellerId != sellerId) {
      throw const AppException('Only the seller can message about this request.', kind: AppErrorKind.permission);
    }
    final chat = await _chats.createIfMissing(_newChat(
      itemId: request.itemId,
      sellerId: sellerId,
      buyerId: request.buyerId,
      itemTitle: request.itemTitle,
      itemPhotoUrl: request.itemPhotoUrl,
      sellerName: sellerName,
      buyerName: request.buyerName,
      requestId: request.id,
      deleteAt: Chat.computeDeleteAt(sellerMoveOut, request.buyerMoveDate ?? sellerMoveOut),
    ));
    return chat.id;
  }

  Chat _newChat({
    required String itemId,
    required String sellerId,
    required String buyerId,
    required String itemTitle,
    required String? itemPhotoUrl,
    required String sellerName,
    required String buyerName,
    required DateTime deleteAt,
    String? requestId,
  }) =>
      Chat(
        id: Chat.idFor(itemId, buyerId),
        itemId: itemId,
        sellerId: sellerId,
        buyerId: buyerId,
        itemTitle: itemTitle,
        itemPhotoUrl: itemPhotoUrl,
        sellerName: sellerName,
        buyerName: buyerName,
        requestId: requestId,
        deleteAt: deleteAt,
        createdAt: _now(),
      );

  /// Streams one chat as it changes, or null once it is deleted.
  Stream<Chat?> watchChat(String chatId) => _chats.watchById(chatId);

  /// Streams the chat's latest messages, oldest first.
  Stream<List<Message>> watchMessages(String chatId) => _chats.watchMessages(chatId);

  /// Every chat the user is in, as buyer or seller, newest message first.
  /// Chats with no messages yet, or past their deletion time, are left out.
  Stream<List<Chat>> watchMine(String userId) =>
      _combine(_chats.watchForBuyer(userId), _chats.watchForSeller(userId)).map(_visible);

  /// The seller's chats on one item, for the item's page (FR-11).
  Stream<List<Chat>> watchForItem(String itemId, {required String sellerId}) =>
      _chats.watchForItem(itemId, sellerId: sellerId).map(_visible);

  List<Chat> _visible(List<Chat> chats) {
    final now = _now();
    return chats.where((c) => c.hasMessages && !c.isExpired(now)).toList()
      ..sort((a, b) => b.lastMessageAt!.compareTo(a.lastMessageAt!));
  }

  /// Sends [text] from [senderId] in [chat].
  ///
  /// Throws [AppException] if the text is empty or too long, the sender isn't
  /// in the chat, or the chat has ended.
  Future<void> send(Chat chat, {required String senderId, required String text}) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      throw const AppException('Type a message first.', kind: AppErrorKind.validation);
    }
    if (trimmed.length > Message.maxLength) {
      throw const AppException('Keep messages under ${Message.maxLength} characters.', kind: AppErrorKind.validation);
    }
    _checkOpen(chat, senderId);
    final message = Message(id: '', chatId: chat.id, senderId: senderId, text: trimmed, sentAt: _now());
    chat.recordMessage(message);
    await _chats.addMessage(chat, message);
  }

  /// "Share my number" (FR-36): the other person sees [user]'s phone, if they
  /// added one, and their email. It can't be taken back while the chat lasts.
  Future<void> shareMyNumber(Chat chat, User user) async {
    _checkOpen(chat, user.id);
    if (chat.hasShared(user.id)) return;
    final now = _now();
    chat.shareMyNumber(user.id, phone: user.phone, email: user.email, now: now);
    final notice = Message(
      id: '',
      chatId: chat.id,
      senderId: user.id,
      text: '${user.firstName} shared their ${user.phone == null ? 'email' : 'number'}.',
      kind: MessageKind.contactShared,
      sentAt: now,
    );
    chat.recordMessage(notice);
    await _chats.shareContact(chat, user.id, notice);
  }

  /// Marks the chat read for [userId], if they have something unread.
  Future<void> markRead(Chat chat, String userId) async {
    if (!chat.isParticipant(userId) || !chat.isUnreadFor(userId)) return;
    chat.markRead(userId, _now());
    await _chats.saveReadAt(chat, userId);
  }

  void _checkOpen(Chat chat, String userId) {
    if (!chat.isParticipant(userId)) {
      throw const AppException("You aren't in this chat.", kind: AppErrorKind.permission);
    }
    if (chat.isExpired(_now())) {
      throw const AppException('This chat has ended and is being deleted.', kind: AppErrorKind.validation);
    }
  }

  /// Emits both lists together once each has a value, and again on every change.
  static Stream<List<Chat>> _combine(Stream<List<Chat>> a, Stream<List<Chat>> b) {
    late final StreamController<List<Chat>> controller;
    StreamSubscription<List<Chat>>? subA;
    StreamSubscription<List<Chat>>? subB;
    List<Chat>? lastA;
    List<Chat>? lastB;

    void emit() {
      if (lastA == null || lastB == null) return;
      final byId = {for (final c in [...lastA!, ...lastB!]) c.id: c};
      controller.add(byId.values.toList());
    }

    controller = StreamController<List<Chat>>(
      onListen: () {
        subA = a.listen((v) {
          lastA = v;
          emit();
        }, onError: controller.addError);
        subB = b.listen((v) {
          lastB = v;
          emit();
        }, onError: controller.addError);
      },
      onCancel: () async {
        await subA?.cancel();
        await subB?.cancel();
      },
    );
    return controller.stream;
  }
}
