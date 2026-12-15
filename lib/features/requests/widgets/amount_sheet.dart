import 'package:flutter/material.dart';

import '../../../core/utils/money_utils.dart';
import '../../../data/models/request.dart';

/// What the user entered in an [AmountSheet].
class AmountResult {
  /// Creates a result with the amount in [cents] and an optional [message].
  const AmountResult(this.cents, this.message);

  /// The amount the user entered, in cents.
  final int cents;
  /// The message the user wrote, or null if they wrote nothing.
  final String? message;
}

/// A bottom sheet for one amount and an optional message. Used for "Offer a
/// price", "Buy", counters, offering again, and the advance when accepting
/// (FR-15, FR-16, FR-21). Notes explain what happens next in plain words (NFR-7).
class AmountSheet extends StatefulWidget {
  /// Creates the sheet with a [title] and a [confirmLabel] for its button.
  const AmountSheet({
    super.key,
    required this.title,
    required this.confirmLabel,
    this.subtitle,
    this.notes = const [],
    this.fixedCents,
    this.initialCents,
    this.minCents = 0,
    this.maxCents = MoneyUtils.maxPriceCents,
    this.amountLabel = 'Amount',
    this.allowMessage = true,
    this.messageHint = 'Add a message (optional)',
  });

  /// The heading at the top of the sheet.
  final String title;
  /// A line under the heading, or null for none.
  final String? subtitle;

  /// The button label for the current amount, for example "Offer $35".
  final String Function(int? cents) confirmLabel;
  /// Short notes under the fields that say what happens next.
  final List<String> notes;

  /// Set for "Buy": the amount is the listed price and can't be changed.
  final int? fixedCents;
  /// The amount filled in when the sheet opens, or null for an empty box.
  final int? initialCents;
  /// The lowest amount allowed, in cents.
  final int minCents;
  /// The highest amount allowed, in cents.
  final int maxCents;
  /// The label of the amount box.
  final String amountLabel;
  /// Whether to show the optional message box.
  final bool allowMessage;
  /// The hint shown in the empty message box.
  final String messageHint;

  /// Opens [sheet] as a bottom sheet and returns what the user entered,
  /// or null if they cancelled.
  static Future<AmountResult?> show(BuildContext context, AmountSheet sheet) {
    return showModalBottomSheet<AmountResult>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => sheet,
    );
  }

  @override
  State<AmountSheet> createState() => _AmountSheetState();
}

class _AmountSheetState extends State<AmountSheet> {
  late final TextEditingController _amount = TextEditingController(text: MoneyUtils.toInput(widget.initialCents));
  final TextEditingController _message = TextEditingController();

  @override
  void dispose() {
    _amount.dispose();
    _message.dispose();
    super.dispose();
  }

  int? get _cents {
    if (widget.fixedCents != null) return widget.fixedCents;
    final cents = MoneyUtils.parseDollars(_amount.text);
    if (cents == null || cents < widget.minCents || cents > widget.maxCents) return null;
    return cents;
  }

  String? get _amountError {
    if (widget.fixedCents != null || _amount.text.trim().isEmpty || _cents != null) return null;
    return 'Enter an amount from ${MoneyUtils.format(widget.minCents)} to ${MoneyUtils.format(widget.maxCents)}.';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cents = _cents;
    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(header: true, child: Text(widget.title, style: theme.textTheme.titleLarge)),
              if (widget.subtitle != null) ...[
                const SizedBox(height: 4),
                Text(widget.subtitle!, style: muted),
              ],
              const SizedBox(height: 16),
              if (widget.fixedCents == null)
                TextField(
                  controller: _amount,
                  autofocus: true,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: widget.amountLabel,
                    prefixText: r'$ ',
                    errorText: _amountError,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              if (widget.allowMessage) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _message,
                  maxLength: Request.maxMessageLength,
                  minLines: 1,
                  maxLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(hintText: widget.messageHint),
                ),
              ],
              for (final note in widget.notes) ...[
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Icon(Icons.info_outline, size: 18, color: theme.colorScheme.onSurfaceVariant),
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Text(note, style: muted)),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              FilledButton(
                onPressed: cents == null
                    ? null
                    : () => Navigator.pop(
                          context,
                          AmountResult(cents, _message.text.trim().isEmpty ? null : _message.text.trim()),
                        ),
                child: Text(widget.confirmLabel(cents)),
              ),
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            ],
          ),
        ),
      ),
    );
  }
}
