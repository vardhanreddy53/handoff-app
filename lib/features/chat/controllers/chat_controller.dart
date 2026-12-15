import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/errors/app_exception.dart';
import '../../../data/models/chat.dart';
import '../../../data/models/message.dart';
import '../../../data/models/user.dart';
import '../../../services/chat_service.dart';

/// One chat, kept live (FR-36): its messages, sending, "Share my number",
/// and marking it read while it is open.
class ChatController extends ChangeNotifier {
  /// Creates the state for the chat [chatId] and watches it live.
  ChatController(this._chats, {required this.chatId, required this.userId}) {
    _listen();
  }

  final ChatService _chats;
  /// The chat to show.
  final String chatId;
  /// The signed-in user, either the buyer or the seller in the chat.
  final String userId;

  StreamSubscription<Chat?>? _chatSub;
  StreamSubscription<List<Message>>? _messageSub;
  bool _disposed = false;

  Chat? _chat;
  List<Message> _messages = const [];
  bool _loading = true;
  bool _gone = false;
  bool _sharing = false;
  AppException? _error;

  /// The live chat, or null while loading or when it is gone.
  Chat? get chat => _chat;

  /// Oldest first.
  List<Message> get messages => _messages;
  /// True until the chat first loads.
  bool get loading => _loading;

  /// The chat was deleted, or this user can't see it.
  bool get gone => _gone;
  /// True while "Share my number" is being saved.
  bool get sharing => _sharing;
  /// The last problem with sending or sharing, or null.
  AppException? get error => _error;

  /// True when the signed-in user is the seller in this chat.
  bool get isSeller => _chat?.isSeller(userId) ?? false;
  /// The other person's full name, or an empty string before the chat loads.
  String get otherName => _chat?.otherName(userId) ?? '';
  /// The other person's first name, for buttons and dialogs.
  String get otherFirstName => otherName.split(' ').first;
  /// True once the signed-in user has shared their number in this chat.
  bool get iShared => _chat?.hasShared(userId) ?? false;

  /// The other person's phone and email, once they've shared them.
  SharedContact? get otherContact {
    final chat = _chat;
    return chat?.contactOf(chat.otherId(userId));
  }

  /// True once the chat's deletion time has come.
  bool get isExpired => _chat?.isExpired(_chats.now()) ?? false;

  void _listen() {
    _chatSub = _chats.watchChat(chatId).listen(_onChat, onError: _onChatError);
    _messageSub = _chats.watchMessages(chatId).listen(
      (messages) {
        _messages = messages;
        _notify();
      },
      onError: (Object _) {}, // The chat stream reports the problem.
    );
  }

  void _onChat(Chat? chat) {
    _loading = false;
    if (chat == null || !chat.isParticipant(userId)) {
      _gone = true;
      _chat = null;
      _notify();
      return;
    }
    _gone = false;
    _chat = chat;
    _notify();
    _markRead(chat);
  }

  void _onChatError(Object _) {
    _loading = false;
    _gone = true;
    _notify();
  }

  /// Reading happens by having the chat open, so a failure here isn't shown.
  Future<void> _markRead(Chat chat) async {
    try {
      await _chats.markRead(chat, userId);
    } catch (_) {}
  }

  /// Sends [text]. The message shows at once; this completes when it is saved.
  /// Returns false and sets [error] if it can't be sent.
  Future<bool> send(String text) async {
    final chat = _chat;
    if (chat == null) return false;
    _error = null;
    _notify();
    return _run(() => _chats.send(chat, senderId: userId, text: text));
  }

  /// "Share my number" (FR-36).
  Future<bool> shareMyNumber(User user) async {
    final chat = _chat;
    if (chat == null || _sharing) return false;
    _sharing = true;
    _error = null;
    _notify();
    try {
      return await _run(() => _chats.shareMyNumber(chat, user));
    } finally {
      _sharing = false;
      _notify();
    }
  }

  /// Hides the last error.
  void clearError() {
    if (_error == null) return;
    _error = null;
    _notify();
  }

  Future<bool> _run(Future<void> Function() action) async {
    try {
      await action();
      return true;
    } on AppException catch (e) {
      _error = e;
      _notify();
      return false;
    } catch (e) {
      _error = AppException(AppException.generic.message, cause: e);
      _notify();
      return false;
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _chatSub?.cancel();
    _messageSub?.cancel();
    super.dispose();
  }
}
