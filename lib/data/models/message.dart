/// What a chat message is: something a person typed, or the note the app adds
/// when someone shares their number (FR-36).
enum MessageKind {
  text,
  contactShared;

  static MessageKind fromName(String? name) =>
      MessageKind.values.firstWhere((k) => k.name == name, orElse: () => MessageKind.text);
}

/// One message in a chat (FR-36). Stored at `chats/{chatId}/messages/{id}`,
/// so [chatId] comes from the path. Messages are never edited; they go when
/// the chat is deleted.
class Message {
  Message({
    required this.id,
    required this.chatId,
    required this.senderId,
    required this.text,
    required this.sentAt,
    this.kind = MessageKind.text,
  });

  static const int maxLength = 1000;

  /// How much of the last message the chat list shows.
  static const int previewLength = 80;

  final String id;
  final String chatId;
  final String senderId;
  final String text;
  final MessageKind kind;
  final DateTime sentAt;

  bool get isContactShared => kind == MessageKind.contactShared;

  /// The start of the message, on one line, for the chat list.
  String get preview {
    final oneLine = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    return oneLine.length <= previewLength ? oneLine : '${oneLine.substring(0, previewLength - 1)}…';
  }

  Map<String, dynamic> toMap() => {
        'senderId': senderId,
        'text': text,
        'kind': kind.name,
        'sentAt': sentAt,
      };

  factory Message.fromMap(String id, String chatId, Map<String, dynamic> data) => Message(
        id: id,
        chatId: chatId,
        senderId: data['senderId'] as String? ?? '',
        text: data['text'] as String? ?? '',
        kind: MessageKind.fromName(data['kind'] as String?),
        sentAt: data['sentAt'] as DateTime? ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      );
}
