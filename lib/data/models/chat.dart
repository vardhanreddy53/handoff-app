import 'message.dart';

/// A phone number and email one person chose to show in a chat (FR-36).
class SharedContact {
  /// Creates a shared contact.
  const SharedContact({required this.email, required this.sharedAt, this.phone});

  /// The person's phone number. Null when they have none on file.
  final String? phone;
  /// The person's email address.
  final String email;
  /// When the person tapped "Share my number", in UTC.
  final DateTime sharedAt;

  /// The Firestore fields for this contact.
  Map<String, dynamic> toMap() => {'phone': phone, 'email': email, 'sharedAt': sharedAt};

  /// Reads a stored contact. Null when [map] is not a map.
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
  /// Creates a chat.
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
  /// The latest a chat is deleted, in days after the later move.
  static const int maxDeleteDays = 15;

  /// The document id: `{itemId}_{buyerId}`.
  final String id;
  /// The item the chat is about.
  final String itemId;
  /// The seller's user id.
  final String sellerId;
  /// The buyer's user id.
  final String buyerId;
  /// The item's title, copied when the chat starts.
  final String itemTitle;
  /// The item's photo for the chat list. Null when there is none.
  final String? itemPhotoUrl;
  /// The seller's name.
  final String sellerName;
  /// The buyer's name.
  final String buyerName;

  /// The request the seller started this chat from, if they started it.
  /// Security rules check it, so a seller can only message someone who asked.
  final String? requestId;

  /// Who has shared their number, keyed by user id.
  final Map<String, SharedContact> sharedContacts;
  /// The start of the latest message, for the chat list.
  String? lastMessagePreview;
  /// When the latest message was sent. Null until the first message.
  DateTime? lastMessageAt;
  /// The user id of who sent the latest message.
  String? lastSenderId;

  /// When each person last read the chat, keyed by user id.
  final Map<String, DateTime> readAt;
  /// When the cleanup function deletes the chat and its messages, in UTC.
  final DateTime deleteAt;
  /// When the chat started, in UTC.
  final DateTime createdAt;

  /// The chat id for one item and one buyer.
  static String idFor(String itemId, String buyerId) => '${itemId}_$buyerId';

  /// [minDeleteDays] after the later of the two moves.
  static DateTime computeDeleteAt(DateTime sellerMoveOut, DateTime buyerMoveIn) {
    final later = sellerMoveOut.isAfter(buyerMoveIn) ? sellerMoveOut : buyerMoveIn;
    return later.toUtc().add(const Duration(days: minDeleteDays));
  }

  /// Whether [userId] is the buyer or the seller in this chat.
  bool isParticipant(String userId) => userId == sellerId || userId == buyerId;

  /// Whether [userId] is the seller.
  bool isSeller(String userId) => userId == sellerId;

  /// The other person in the chat.
  String otherId(String userId) => userId == sellerId ? buyerId : sellerId;

  /// The other person's name, as [userId] sees the chat.
  String otherName(String userId) => userId == sellerId ? buyerName : sellerName;

  /// Whether [userId] has shared their number.
  bool hasShared(String userId) => sharedContacts.containsKey(userId);

  /// The number and email [userId] shared, or null if they haven't.
  SharedContact? contactOf(String userId) => sharedContacts[userId];

  /// The chat has ended: no new messages, and it is being deleted.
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

  /// The Firestore fields for this chat.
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

  /// Reads a chat stored under [id].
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
