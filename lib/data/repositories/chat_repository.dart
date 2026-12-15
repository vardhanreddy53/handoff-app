import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/constants/firestore_paths.dart';
import '../../core/errors/app_exception.dart';
import '../models/chat.dart';
import '../models/message.dart';
import 'repository.dart';

/// Chats and their messages (FR-36).
///
/// Security rules let only the seller and the buyer read a chat, so list
/// queries filter on `sellerId` or `buyerId` and sort on the phone (no
/// composite index needed). Chats are deleted by a Cloud Function, never by
/// the app.
abstract interface class ChatRepository implements Repository<Chat> {
  /// Saves [chat] unless one with its id already exists, and returns the stored chat.
  Future<Chat> createIfMissing(Chat chat);

  /// Streams the chats where [buyerId] is the buyer.
  Stream<List<Chat>> watchForBuyer(String buyerId);

  /// Streams the chats where [sellerId] is the seller.
  Stream<List<Chat>> watchForSeller(String sellerId);

  /// The seller's chats on one item.
  Stream<List<Chat>> watchForItem(String itemId, {required String sellerId});

  /// The latest messages, oldest first.
  Stream<List<Message>> watchMessages(String chatId);

  /// Adds [message] and copies it into the chat's last-message fields, together.
  Future<void> addMessage(Chat chat, Message message);

  /// Shows [userId]'s contact in the chat and adds the "shared their number" note, together.
  Future<void> shareContact(Chat chat, String userId, Message notice);

  /// Saves when [userId] last read the chat.
  Future<void> saveReadAt(Chat chat, String userId);
}

/// `chats/{itemId_buyerId}` and `chats/{id}/messages/{id}`.
///
/// Updates name single fields (`readAt.{uid}`), so the two phones never
/// overwrite each other's changes.
class FirestoreChatRepository extends FirestoreRepository<Chat> implements ChatRepository {
  /// Creates the repository on [firestore].
  FirestoreChatRepository(FirebaseFirestore firestore) : super(firestore, FirestorePaths.chats);

  /// How many messages a chat loads. Chats are short-lived, so this is plenty.
  static const int messageLimit = 300;

  @override
  Chat fromMap(String id, Map<String, dynamic> data) => Chat.fromMap(id, data);

  @override
  Map<String, dynamic> toMap(Chat entity) => entity.toMap();

  @override
  String idOf(Chat entity) => entity.id;

  CollectionReference<Map<String, dynamic>> _messages(String chatId) =>
      collection.doc(chatId).collection(FirestorePaths.messages);

  @override
  Future<Chat> createIfMissing(Chat chat) => _guard(() => firestore.runTransaction((t) async {
        final ref = collection.doc(chat.id);
        final existing = fromSnapshot(await t.get(ref));
        if (existing != null) return existing;
        t.set(ref, toMap(chat));
        return chat;
      }));

  List<Chat> _list(QuerySnapshot<Map<String, dynamic>> snapshot) =>
      snapshot.docs.map(fromSnapshot).whereType<Chat>().toList();

  @override
  Stream<List<Chat>> watchForBuyer(String buyerId) =>
      collection.where('buyerId', isEqualTo: buyerId).snapshots().map(_list);

  @override
  Stream<List<Chat>> watchForSeller(String sellerId) =>
      collection.where('sellerId', isEqualTo: sellerId).snapshots().map(_list);

  @override
  Stream<List<Chat>> watchForItem(String itemId, {required String sellerId}) => collection
      .where('itemId', isEqualTo: itemId)
      .where('sellerId', isEqualTo: sellerId)
      .snapshots()
      .map(_list);

  @override
  Stream<List<Message>> watchMessages(String chatId) => _messages(chatId)
      .orderBy('sentAt', descending: true)
      .limit(messageLimit)
      .snapshots()
      .map((snapshot) => snapshot.docs.reversed
          .map((doc) => Message.fromMap(doc.id, chatId, FirestoreRepository.convertTimestamps(doc.data())))
          .toList());

  @override
  Future<void> addMessage(Chat chat, Message message) => _guard(() {
        final batch = firestore.batch()
          ..set(_messages(chat.id).doc(), message.toMap())
          ..update(collection.doc(chat.id), {
            'lastMessagePreview': message.preview,
            'lastMessageAt': message.sentAt,
            'lastSenderId': message.senderId,
            'readAt.${message.senderId}': message.sentAt,
          });
        return batch.commit();
      });

  @override
  Future<void> shareContact(Chat chat, String userId, Message notice) => _guard(() {
        final contact = chat.contactOf(userId);
        if (contact == null) throw StateError('Call Chat.shareMyNumber first');
        final batch = firestore.batch()
          ..set(_messages(chat.id).doc(), notice.toMap())
          ..update(collection.doc(chat.id), {
            'sharedContacts.$userId': contact.toMap(),
            'lastMessagePreview': notice.preview,
            'lastMessageAt': notice.sentAt,
            'lastSenderId': userId,
            'readAt.$userId': notice.sentAt,
          });
        return batch.commit();
      });

  @override
  Future<void> saveReadAt(Chat chat, String userId) {
    final read = chat.readAt[userId];
    if (read == null) return Future.value();
    return _guard(() => collection.doc(chat.id).update({'readAt.$userId': read}));
  }

  static Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on FirebaseException catch (e) {
      throw switch (e.code) {
        'permission-denied' => AppException(
            "You can't send messages in this chat any more.",
            kind: AppErrorKind.permission,
            cause: e,
          ),
        'not-found' => AppException('This chat was deleted.', kind: AppErrorKind.notFound, cause: e),
        _ => AppException("We couldn't send this. Check your connection and try again.",
            kind: AppErrorKind.network, cause: e),
      };
    }
  }
}
