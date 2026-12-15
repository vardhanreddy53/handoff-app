import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/money_utils.dart';
import '../../../core/utils/time_formatter.dart';
import '../../../core/widgets/error_retry_view.dart';
import '../../../core/widgets/item_photo.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../data/models/deal.dart';
import '../../requests/widgets/amount_sheet.dart';
import '../controllers/advance_controller.dart';

/// The seller's side of the advance (FR-21). Before it's sent: answer the
/// buyer's request for a different amount, or change it. Once the buyer says
/// it's sent: "Did you get Arjun's advance?" Confirm marks the item sold;
/// "Not received" asks the buyer to check and send again.
class ConfirmAdvanceScreen extends StatelessWidget {
  /// Creates the seller's advance screen.
  const ConfirmAdvanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = context.watch<AdvanceController>();
    final deal = c.deal;

    if (c.loading) return Scaffold(appBar: AppBar(), body: const LoadingView());
    if (deal == null) {
      return Scaffold(appBar: AppBar(), body: ErrorRetryView(message: c.error?.message ?? "We couldn't find this deal."));
    }

    final buyer = _first(deal.buyerName);
    final advance = deal.advance;
    final amount = MoneyUtils.format(advance.requestedCents);
    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final change = advance.changeRequestedCents;

    final (String heading, String body) = switch (deal.status) {
      _ when deal.awaitingSellerCheck => (
          "Did you get $buyer's advance?",
          '$buyer says they sent ${MoneyUtils.format(advance.sentCents ?? advance.requestedCents)}'
              '${advance.method == null ? '' : ' with ${advance.method!.label}'}'
              '${advance.sentAt == null ? '' : ' on ${TimeFormatter.formatBostonDate(advance.sentAt!, withTime: true)} Boston'}. '
              'Check your payment app before you confirm.',
        ),
      _ when deal.needsResend => (
          "You said the advance didn't arrive",
          '$buyer was asked to check and send it again.',
        ),
      DealStatus.awaitingConfirmation => (
          change != null ? '$buyer asked for a different advance' : 'You asked $buyer for $amount',
          change != null
              ? '$buyer asks for ${MoneyUtils.format(change)} instead of $amount'
                  '${advance.changeRequestNote == null ? '.' : ': "${advance.changeRequestNote}"'}'
              : '$buyer has until ${TimeFormatter.formatBostonDate(deal.confirmBy, withTime: true)} Boston to send it. '
                  'You can change the amount until then.',
        ),
      DealStatus.sold => ('Sold to $buyer', 'The balance is paid after the move-in check.'),
      _ => ('This deal has ended', ''),
    };

    return Scaffold(
      appBar: AppBar(title: const Text('Advance')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: SizedBox.square(dimension: 48, child: ItemPhoto(url: deal.itemPhotoUrl)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(deal.itemTitle, style: theme.textTheme.titleMedium),
                          Text(
                            '${MoneyUtils.format(deal.agreedPriceCents)} to ${deal.buyerName}. Advance $amount.',
                            style: muted,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Semantics(header: true, liveRegion: true, child: Text(heading, style: theme.textTheme.titleLarge)),
            if (body.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(body, style: theme.textTheme.bodyLarge),
            ],
            const SizedBox(height: 12),
            Text("Handoff doesn't hold, check, or refund money. It only records what you both say.", style: muted),
            if (c.error != null) ...[
              const SizedBox(height: 12),
              Semantics(liveRegion: true, child: Text(c.error!.message, style: TextStyle(color: theme.colorScheme.error))),
            ],
          ],
        ),
      ),
      bottomNavigationBar: _actions(context, c, deal),
    );
  }

  static Widget? _actions(BuildContext context, AdvanceController c, Deal deal) {
    final buttons = <Widget>[];
    final change = deal.advance.changeRequestedCents;
    if (deal.awaitingSellerCheck) {
      buttons
        ..add(PrimaryButton(label: 'Yes, I got it', loading: c.busy, onPressed: () => _confirm(context, c)))
        ..add(TextButton(onPressed: c.busy ? null : () => _notReceived(context, c), child: const Text('Not received')));
    } else if (deal.isAwaitingConfirmation && c.canChangeAmount) {
      if (change != null) {
        buttons
          ..add(PrimaryButton(
            label: 'Change to ${MoneyUtils.format(change)}',
            loading: c.busy,
            onPressed: () => c.updateAdvance(change),
          ))
          ..add(TextButton(
            onPressed: c.busy ? null : c.keepAdvance,
            child: Text('Keep ${MoneyUtils.format(deal.advance.requestedCents)}'),
          ));
      }
      buttons.add(TextButton(
        onPressed: c.busy ? null : () => _setAmount(context, c, deal),
        child: Text(change != null ? 'Set another amount' : 'Change the advance'),
      ));
    }
    if (buttons.isEmpty) return null;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: buttons),
      ),
    );
  }

  static String _first(String name) {
    final first = name.trim().split(RegExp(r'\s+')).first;
    return first.isEmpty ? 'The buyer' : first;
  }

  static Future<void> _confirm(BuildContext context, AdvanceController c) async {
    if (await c.confirmReceived() && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Sold to ${_first(c.deal?.buyerName ?? '')}.')),
      );
    }
  }

  static Future<void> _notReceived(BuildContext context, AdvanceController c) async {
    final buyer = _first(c.deal?.buyerName ?? '');
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Didn't get it?"),
        content: Text('$buyer is asked to check and send it again. The item stays held for $buyer.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Go back')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Not received')),
        ],
      ),
    );
    if (sure == true) await c.notReceived();
  }

  static Future<void> _setAmount(BuildContext context, AdvanceController c, Deal deal) async {
    final result = await AmountSheet.show(
      context,
      AmountSheet(
        title: 'Change the advance',
        subtitle: 'Agreed price ${MoneyUtils.format(deal.agreedPriceCents)}',
        amountLabel: 'Advance you ask for',
        initialCents: deal.advance.requestedCents,
        maxCents: deal.agreedPriceCents,
        allowMessage: false,
        notes: [r'$0 means the item is sold as soon as the buyer confirms.'],
        confirmLabel: (cents) => cents == null ? 'Save' : 'Ask for ${MoneyUtils.format(cents)}',
      ),
    );
    if (result != null) await c.updateAdvance(result.cents);
  }
}
