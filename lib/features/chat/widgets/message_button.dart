import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/errors/app_exception.dart';
import '../../../services/chat_service.dart';

/// "Message Maya" (FR-36). Opens the chat, starting it first if needed, and
/// shows why if it can't. Used on the item page, Requests, and deals, so each
/// screen only says how to start its chat.
///
/// [start] returns the chat id, usually from [ChatService.startAsBuyer] or
/// [ChatService.startAsSeller]. With [compact], it is an icon button with
/// [label] as its tooltip.
class MessageButton extends StatefulWidget {
  /// Creates a button that opens the chat returned by [start].
  const MessageButton({
    super.key,
    required this.label,
    required this.start,
    this.compact = false,
    this.enabled = true,
  });

  /// The button text, such as "Message Maya". Also the tooltip when [compact].
  final String label;
  /// Starts the chat, or finds it, and returns its id.
  final Future<String> Function(ChatService chats) start;
  /// Shows a small icon button instead of a full button.
  final bool compact;
  /// When false, the button is turned off.
  final bool enabled;

  @override
  State<MessageButton> createState() => _MessageButtonState();
}

class _MessageButtonState extends State<MessageButton> {
  bool _opening = false;

  Future<void> _open() async {
    setState(() => _opening = true);
    try {
      final chatId = await widget.start(context.read<ChatService>());
      if (mounted) await context.push(Routes.chat(chatId));
    } on AppException catch (e) {
      _show(e.message);
    } catch (_) {
      _show("We couldn't open the chat. Check your connection and try again.");
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  void _show(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final onPressed = _opening || !widget.enabled ? null : _open;
    if (widget.compact) {
      return IconButton.outlined(
        tooltip: widget.label,
        onPressed: onPressed,
        icon: const Icon(Icons.chat_bubble_outline),
      );
    }
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: _opening
          ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
          : const Icon(Icons.chat_bubble_outline),
      label: Text(widget.label),
    );
  }
}
