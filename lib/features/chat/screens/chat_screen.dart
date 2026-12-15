import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/utils/time_formatter.dart';
import '../../../data/models/chat.dart';
import '../../../data/models/message.dart';
import '../../../data/models/user.dart';
import '../../auth/controllers/auth_controller.dart';
import '../controllers/chat_controller.dart';

/// One chat between a buyer and a seller about one item (US-8, FR-36).
///
/// The deletion date is always at the top. Phone numbers and emails stay
/// hidden until a person taps "Share my number". Times are Boston time, like
/// the rest of the app. Needs a [ChatController] above it.
class ChatScreen extends StatefulWidget {
  /// Creates the chat screen.
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send(ChatController chat) async {
    final text = _text.text;
    if (text.trim().isEmpty) return;
    _text.clear();
    final ok = await chat.send(text);
    // Give the words back so nothing typed is lost.
    if (!ok && mounted && _text.text.isEmpty) _text.text = text;
  }

  Future<void> _share(ChatController chat) async {
    final user = context.read<AuthController>().user;
    if (user == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => _ShareDialog(user: user, otherFirstName: chat.otherFirstName),
    );
    if (confirmed != true || !mounted) return;
    final ok = await chat.shareMyNumber(user);
    if (ok && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('${chat.otherFirstName} can now see your contact details.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final chat = context.watch<ChatController>();
    final theme = Theme.of(context);
    final data = chat.chat;

    if (chat.loading) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (chat.gone || data == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('This chat was deleted.', style: theme.textTheme.titleMedium, textAlign: TextAlign.center),
                const SizedBox(height: 8),
                Text(
                  'Chats are removed ${Chat.minDeleteDays} days after the move.',
                  style: theme.textTheme.bodyLarge,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(chat.otherName, overflow: TextOverflow.ellipsis),
            Text(
              data.itemTitle,
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => Column(
            children: [
              // At large text sizes the panel scrolls, so the messages keep their room (NFR-6).
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: constraints.maxHeight * 0.4),
                child: SingleChildScrollView(
                  child: _TopPanel(chat: chat, data: data, onShare: () => _share(chat)),
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: _Messages(chat: chat, data: data),
              ),
              if (chat.error != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(chat.error!.message, style: TextStyle(color: theme.colorScheme.error)),
                  ),
                ),
              if (chat.isExpired)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'This chat has ended and is being deleted.',
                    style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                )
              else
                _Composer(controller: _text, onSend: () => _send(chat)),
            ],
          ),
        ),
      ),
    );
  }
}

/// The deletion date, and either the other person's contact or "Share my number".
class _TopPanel extends StatelessWidget {
  const _TopPanel({required this.chat, required this.data, required this.onShare});

  final ChatController chat;
  final Chat data;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final contact = chat.otherContact;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.schedule, size: 18, color: theme.colorScheme.onSurfaceVariant),
              const SizedBox(width: 8),
              Expanded(
                child: Text('This chat is deleted on ${TimeFormatter.formatBostonDate(data.deleteAt)}.', style: muted),
              ),
            ],
          ),
          if (contact != null) ...[
            const SizedBox(height: 8),
            _ContactCard(name: chat.otherFirstName, contact: contact),
          ],
          const SizedBox(height: 4),
          if (chat.iShared)
            Text('You shared your contact details.', style: muted)
          else
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                Text('Phone numbers and emails stay hidden.', style: muted),
                TextButton.icon(
                  onPressed: chat.sharing || chat.isExpired ? null : onShare,
                  icon: const Icon(Icons.contact_phone_outlined, size: 18),
                  label: const Text('Share my number'),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// The other person's shared phone and email, each one tap to call or write.
class _ContactCard extends StatelessWidget {
  const _ContactCard({required this.name, required this.contact});

  final String name;
  final SharedContact contact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSecondaryContainer;
    final phone = contact.phone;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: theme.colorScheme.secondaryContainer, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("$name's contact", style: theme.textTheme.titleSmall?.copyWith(color: color)),
          if (phone != null)
            _ContactLine(
              icon: Icons.phone_outlined,
              text: phone,
              uri: Uri(scheme: 'tel', path: phone),
              color: color,
            ),
          _ContactLine(
            icon: Icons.mail_outline,
            text: contact.email,
            uri: Uri(scheme: 'mailto', path: contact.email),
            color: color,
          ),
        ],
      ),
    );
  }
}

class _ContactLine extends StatelessWidget {
  const _ContactLine({required this.icon, required this.text, required this.uri, required this.color});

  final IconData icon;
  final String text;
  final Uri uri;
  final Color color;

  /// One tap target at least 48 tall (NFR-6): tap to call or email, or
  /// long-press to copy. A screen reader reads it as one link with the number
  /// or address as its label.
  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Semantics(
        link: true,
        child: InkWell(
          onTap: () => launchUrl(uri),
          onLongPress: () => _copy(context),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppConstants.minTouchTarget),
            child: Row(
              children: [
                Icon(icon, size: 18, color: color),
                const SizedBox(width: 8),
                Flexible(child: Text(text, style: TextStyle(color: color))),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Copied.')));
  }
}

/// Messages, newest at the bottom, with a date line wherever the day changes.
class _Messages extends StatelessWidget {
  const _Messages({required this.chat, required this.data});

  final ChatController chat;
  final Chat data;

  static String _day(DateTime utc) => DateFormat('EEE, MMM d').format(TimeFormatter.toBoston(utc));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final messages = chat.messages;
    if (messages.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            chat.isSeller
                ? 'Say hi to ${chat.otherFirstName}. You can answer questions or plan a pickup.'
                : 'Say hi to ${chat.otherFirstName}. Ask about the item or plan a pickup.',
            style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    // Built from the bottom up, so the newest message is in view.
    return ListView.builder(
      reverse: true,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      itemCount: messages.length,
      itemBuilder: (context, i) {
        final index = messages.length - 1 - i;
        final message = messages[index];
        final newDay = index == 0 || _day(messages[index - 1].sentAt) != _day(message.sentAt);
        return Column(
          children: [
            if (newDay)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(_day(message.sentAt), style: theme.textTheme.labelMedium),
              ),
            message.isContactShared
                ? _Notice(text: message.text)
                : _Bubble(
                    message: message,
                    mine: message.senderId == chat.userId,
                    senderName: message.senderId == chat.userId ? 'You' : chat.otherFirstName,
                  ),
          ],
        );
      },
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, required this.mine, required this.senderName});

  final Message message;
  final bool mine;
  final String senderName;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final background = mine ? scheme.primary : scheme.surfaceContainerHighest;
    final foreground = mine ? scheme.onPrimary : scheme.onSurface;
    final time = DateFormat('h:mm a').format(TimeFormatter.toBoston(message.sentAt));

    return Semantics(
      label: '$senderName, $time',
      child: Align(
        alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 3),
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadiusDirectional.only(
                topStart: const Radius.circular(16),
                topEnd: const Radius.circular(16),
                bottomStart: Radius.circular(mine ? 16 : 4),
                bottomEnd: Radius.circular(mine ? 4 : 16),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                SelectableText(message.text, style: theme.textTheme.bodyLarge?.copyWith(color: foreground)),
                const SizedBox(height: 2),
                ExcludeSemantics(
                  child: Text(
                    time,
                    style: theme.textTheme.labelSmall?.copyWith(color: foreground.withValues(alpha: 0.75)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Maya shared their number." in the middle of the chat.
class _Notice extends StatelessWidget {
  const _Notice({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({required this.controller, required this.onSend});

  final TextEditingController controller;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              minLines: 1,
              maxLines: 5,
              maxLength: Message.maxLength,
              textCapitalization: TextCapitalization.sentences,
              // Show the count only near the limit.
              buildCounter: (_, {required currentLength, required isFocused, maxLength}) =>
                  currentLength > Message.maxLength - 100 ? Text('$currentLength / $maxLength') : null,
              decoration: const InputDecoration(hintText: 'Message', border: OutlineInputBorder()),
            ),
          ),
          const SizedBox(width: 8),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (_, value, _) => IconButton.filled(
              tooltip: 'Send',
              onPressed: value.text.trim().isEmpty ? null : onSend,
              icon: const Icon(Icons.send),
            ),
          ),
        ],
      ),
    );
  }
}

/// Says exactly what the other person will see before anything is shared.
class _ShareDialog extends StatelessWidget {
  const _ShareDialog({required this.user, required this.otherFirstName});

  final User user;
  final String otherFirstName;

  @override
  Widget build(BuildContext context) {
    final phone = user.phone;
    return AlertDialog(
      title: Text('Share with $otherFirstName?'),
      content: Text(
        phone == null
            ? "You haven't added a phone number, so $otherFirstName will see your email, ${user.email}. "
                  'You can add a phone number in Profile. This stays shared until the chat is deleted.'
            : '$otherFirstName will see your phone number, $phone, and your email, ${user.email}. '
                  'This stays shared until the chat is deleted.',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Share')),
      ],
    );
  }
}
