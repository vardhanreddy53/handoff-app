import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/errors/app_exception.dart';
import '../../../data/models/chat.dart';
import '../../../services/chat_service.dart';

/// A list of chats (FR-36): every chat the user is in, or, with [itemId], the
/// seller's chats on one item. Newest message first.
class ChatListController extends ChangeNotifier {
  /// Creates the list for [userId], or only the chats on [itemId], and
  /// watches it live.
  ChatListController(this._chats, {required this.userId, this.itemId}) {
    _listen();
  }

  final ChatService _chats;
  /// The signed-in user. When empty, the list stays empty.
  final String userId;

  /// Only chats about this item, for the seller's item page.
  final String? itemId;

  StreamSubscription<List<Chat>>? _sub;
  bool _disposed = false;

  List<Chat> _list = const [];
  bool _loading = true;
  AppException? _error;

  /// The chats, newest message first.
  List<Chat> get chats => _list;
  /// True until the chats first load.
  bool get loading => _loading;
  /// The problem loading the chats, or null.
  AppException? get error => _error;

  /// The current time, from the same clock the chat service uses.
  DateTime now() => _chats.now();

  /// Chats where the other person wrote since this user last looked.
  int get unreadCount => _list.where((c) => c.isUnreadFor(userId)).length;

  void _listen() {
    if (userId.isEmpty) {
      _loading = false;
      return;
    }
    final itemId = this.itemId;
    final stream = itemId == null ? _chats.watchMine(userId) : _chats.watchForItem(itemId, sellerId: userId);
    _sub = stream.listen(
      (chats) {
        _list = chats;
        _loading = false;
        _error = null;
        _notify();
      },
      onError: (Object e) {
        _loading = false;
        _error = e is AppException
            ? e
            : const AppException("We couldn't load your chats. Check your connection and try again.",
                kind: AppErrorKind.network);
        _notify();
      },
    );
  }

  /// Starts listening again after an error.
  void retry() {
    _sub?.cancel();
    _loading = true;
    _error = null;
    _notify();
    _listen();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _sub?.cancel();
    super.dispose();
  }
}
