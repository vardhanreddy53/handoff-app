import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/utils/time_formatter.dart';
import '../../../core/widgets/error_retry_view.dart';
import '../../../core/widgets/initials_avatar.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../data/models/chat.dart';
import '../controllers/chat_list_controller.dart';

/// Chats (FR-36), newest message first, unread ones in bold with a dot.
///
/// With [forItem], the seller's chats on one item (from the item's page);
/// otherwise every chat the user is in (from Home). Needs a
/// [ChatListController] above it.
class ChatListScreen extends StatelessWidget {
  /// Creates the chat list. Set [forItem] for the seller's chats on one item.
  const ChatListScreen({super.key, this.forItem = false});

  /// True for the chats on one item, opened from the item's page.
  final bool forItem;

  @override
  Widget build(BuildContext context) {
    final list = context.watch<ChatListController>();
    final theme = Theme.of(context);
    final title = forItem ? 'Chats on this item' : 'Chats';

    final Widget body;
    if (list.loading) {
      body = const LoadingView();
    } else if (list.error != null) {
      body = ErrorRetryView(message: list.error!.message, onRetry: list.retry);
    } else if (list.chats.isEmpty) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            forItem
                ? 'No one has messaged about this item yet.'
                : 'No chats yet. Message a seller from an item, or answer a buyer from your Requests.',
            style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
        ),
      );
    } else {
      body = ListView.separated(
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: list.chats.length,
        separatorBuilder: (_, _) => const Divider(height: 1, indent: 72),
        itemBuilder: (context, i) => _ChatTile(chat: list.chats[i], userId: list.userId, showItem: !forItem, now: list.now()),
      );
    }

    return Scaffold(appBar: AppBar(title: Text(title)), body: SafeArea(child: body));
  }
}

class _ChatTile extends StatelessWidget {
  const _ChatTile({required this.chat, required this.userId, required this.showItem, required this.now});

  final Chat chat;
  final String userId;
  final bool showItem;
  final DateTime now;

  /// "3:05 PM" today, "Mon" this week, "Nov 12" before that. Boston time.
  static String _when(DateTime utc, DateTime now) {
    final local = TimeFormatter.toBoston(utc);
    final days = TimeFormatter.bostonDaysBetween(utc, now);
    if (days == 0) return DateFormat('h:mm a').format(local);
    if (days < 7) return DateFormat('EEE').format(local);
    return DateFormat('MMM d').format(local);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final unread = chat.isUnreadFor(userId);
    final name = chat.otherName(userId);
    final preview = '${chat.lastSenderId == userId ? 'You: ' : ''}${chat.lastMessagePreview ?? ''}';
    final when = _when(chat.lastMessageAt!, now);
    final strong = unread ? FontWeight.w700 : null;

    return Semantics(
      label: unread ? 'Unread.' : null,
      child: ListTile(
        onTap: () => context.push(Routes.chat(chat.id)),
        leading: InitialsAvatar(name: name.isEmpty ? '?' : name),
        title: Text(name, style: TextStyle(fontWeight: strong), overflow: TextOverflow.ellipsis),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (showItem)
              Text(
                chat.isSeller(userId) ? 'About your ${chat.itemTitle}' : chat.itemTitle,
                style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.primary),
                overflow: TextOverflow.ellipsis,
              ),
            Text(
              preview,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontWeight: strong, color: unread ? theme.colorScheme.onSurface : null),
            ),
          ],
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(when, style: theme.textTheme.labelSmall),
            if (unread) ...[
              const SizedBox(height: 6),
              ExcludeSemantics(
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(color: theme.colorScheme.primary, shape: BoxShape.circle),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
