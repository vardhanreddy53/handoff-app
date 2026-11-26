import 'message.dart';

/// A phone number and email one person chose to show in a chat (FR-36).
class SharedContact {
  const SharedContact({required this.email, required this.sharedAt, this.phone});

  final String? phone;
  final String email;
  final DateTime sharedAt;

  Map<String, dynamic> toMap() => {'phone': phone, 'email': email, 'sharedAt': sharedAt};

  static SharedContact? fromMap(Object? map) {
    if (map is! Map) return null;
    return SharedContact(
      phone: map['phone'] as String?,
      email: map['email'] as String? ?? '',
      sharedAt: map['sharedAt'] as DateTime? ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
  }
}

/// A temporary chat between one buyer and the seller about one item (US-8,
/// FR-36). There is one per item and buyer, so its id is `{itemId}_{buyerId}`.
///
/// Phone numbers and emails stay hidden until a person taps "Share my number",
/// which copies theirs into [sharedContacts]. The chat and its messages are
/// deleted at [deleteAt] by a scheduled Cloud Function.
///
/// Item and names are copied in when the chat starts, so the chat list works
/// even after the item is sold to someone else and hidden (FR-18).
class Chat {
  Chat({
    required this.id,
    required this.itemId,
    required this.sellerId,
    required this.buyerId,
    required this.itemTitle,
    required this.sellerName,
    required this.buyerName,
    required this.deleteAt,
    required this.createdAt,
    this.itemPhotoUrl,
    this.requestId,
    Map<String, SharedContact>? sharedContacts,
    this.lastMessagePreview,
    this.lastMessageAt,
    this.lastSenderId,
    Map<String, DateTime>? readAt,
  })  : sharedContacts = sharedContacts ?? {},
        readAt = readAt ?? {};

  /// Chats are deleted 10 to 15 days after the later of the seller's move-out
  /// and the buyer's move-in (US-8). The app sets the earliest of those days,
  /// and the cleanup function runs every hour.
  static const int minDeleteDays = 10;
  static const int maxDeleteDays = 15;

  final String id;
  final String itemId;
  final String sellerId;
  final String buyerId;
  final String itemTitle;
  final String? itemPhotoUrl;
  final String sellerName;
  final String buyerName;

  /// The request the seller started this chat from, if they started it.
  /// Security rules check it, so a seller can only message someone who asked.
  final String? requestId;

  /// Who has shared their number, keyed by user id.
  final Map<String, SharedContact> sharedContacts;
  String? lastMessagePreview;
  DateTime? lastMessageAt;
  String? lastSenderId;

  /// When each person last read the chat, keyed by user id.
  final Map<String, DateTime> readAt;
  final DateTime deleteAt;
  final DateTime createdAt;

  static String idFor(String itemId, String buyerId) => '${itemId}_$buyerId';

  /// [minDeleteDays] after the later of the two moves.
  static DateTime computeDeleteAt(DateTime sellerMoveOut, DateTime buyerMoveIn) {
    final later = sellerMoveOut.isAfter(buyerMoveIn) ? sellerMoveOut : buyerMoveIn;
    return later.toUtc().add(const Duration(days: minDeleteDays));
  }

  bool isParticipant(String userId) => userId == sellerId || userId == buyerId;

  bool isSeller(String userId) => userId == sellerId;

  /// The other person in the chat.
  String otherId(String userId) => userId == sellerId ? buyerId : sellerId;

  String otherName(String userId) => userId == sellerId ? buyerName : sellerName;

  bool hasShared(String userId) => sharedContacts.containsKey(userId);

  SharedContact? contactOf(String userId) => sharedContacts[userId];

  bool isExpired(DateTime now) => !now.isBefore(deleteAt);

  /// A chat with no messages yet isn't shown in chat lists.
  bool get hasMessages => lastMessageAt != null;

  /// The other person wrote since [userId] last opened the chat.
  bool isUnreadFor(String userId) {
    final last = lastMessageAt;
    if (last == null || lastSenderId == userId) return false;
    final read = readAt[userId];
    return read == null || read.isBefore(last);
  }

  /// Copies the latest message into the chat for the chat list. The sender has read it.
  void recordMessage(Message message) {
    lastMessagePreview = message.preview;
    lastMessageAt = message.sentAt;
    lastSenderId = message.senderId;
    readAt[message.senderId] = message.sentAt;
  }

  /// [userId] read everything. Never earlier than the last message, so a
  /// phone whose clock is behind still clears it.
  void markRead(String userId, DateTime now) {
    final last = lastMessageAt;
    readAt[userId] = last != null && last.isAfter(now) ? last : now;
  }

  /// "Share my number": the other person can now see [userId]'s phone and email.
  void shareMyNumber(String userId, {required String? phone, required String email, required DateTime now}) {
    if (!isParticipant(userId)) throw StateError('Only someone in the chat can share their number');
    sharedContacts[userId] = SharedContact(phone: phone, email: email, sharedAt: now);
  }

  Map<String, dynamic> toMap() => {
        'itemId': itemId,
        'sellerId': sellerId,
        'buyerId': buyerId,
        'itemTitle': itemTitle,
        'itemPhotoUrl': itemPhotoUrl,
        'sellerName': sellerName,
        'buyerName': buyerName,
        'requestId': requestId,
        'sharedContacts': {for (final e in sharedContacts.entries) e.key: e.value.toMap()},
        'lastMessagePreview': lastMessagePreview,
        'lastMessageAt': lastMessageAt,
        'lastSenderId': lastSenderId,
        'readAt': readAt,
        'deleteAt': deleteAt,
        'createdAt': createdAt,
      };

  factory Chat.fromMap(String id, Map<String, dynamic> data) {
    final epoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    final shared = data['sharedContacts'];
    final read = data['readAt'];
    return Chat(
      id: id,
      itemId: data['itemId'] as String? ?? '',
      sellerId: data['sellerId'] as String? ?? '',
      buyerId: data['buyerId'] as String? ?? '',
      itemTitle: data['itemTitle'] as String? ?? '',
      itemPhotoUrl: data['itemPhotoUrl'] as String?,
      sellerName: data['sellerName'] as String? ?? '',
      buyerName: data['buyerName'] as String? ?? '',
      requestId: data['requestId'] as String?,
      sharedContacts: {
        if (shared is Map)
          for (final e in shared.entries) e.key as String: ?SharedContact.fromMap(e.value),
      },
      lastMessagePreview: data['lastMessagePreview'] as String?,
      lastMessageAt: data['lastMessageAt'] as DateTime?,
      lastSenderId: data['lastSenderId'] as String?,
      readAt: {
        if (read is Map)
          for (final e in read.entries)
            if (e.value is DateTime) e.key as String: e.value as DateTime,
      },
      deleteAt: data['deleteAt'] as DateTime? ?? epoch,
      createdAt: data['createdAt'] as DateTime? ?? epoch,
    );
  }
}
