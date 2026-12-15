import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../services/chat_service.dart';
import '../controllers/chat_list_controller.dart';

/// The chat icon on Home, with how many chats have something unread (FR-36).
class ChatInboxButton extends StatelessWidget {
  /// Creates the chat button for [userId].
  const ChatInboxButton({super.key, required this.userId});

  /// The signed-in user, whose unread chats are counted.
  final String userId;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => ChatListController(context.read<ChatService>(), userId: userId),
      child: const _Icon(),
    );
  }
}

class _Icon extends StatelessWidget {
  const _Icon();

  @override
  Widget build(BuildContext context) {
    final unread = context.watch<ChatListController>().unreadCount;
    return IconButton(
      tooltip: unread == 0 ? 'Chats' : 'Chats, $unread unread',
      onPressed: () => context.push(Routes.chats),
      icon: Badge(
        isLabelVisible: unread > 0,
        label: Text('$unread'),
        child: const Icon(Icons.chat_bubble_outline),
      ),
    );
  }
}
