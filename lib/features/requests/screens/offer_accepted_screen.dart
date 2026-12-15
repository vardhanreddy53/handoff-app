import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/utils/money_utils.dart';
import '../../../core/utils/time_formatter.dart';
import '../../../core/widgets/error_retry_view.dart';
import '../../../core/widgets/item_photo.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../data/models/deal.dart';
import '../../auth/controllers/auth_controller.dart';
import '../controllers/offer_accepted_controller.dart';
import 'requests_screen.dart' show showCancelDealDialog;

/// The buyer's page after the seller accepts (FR-20). It shows the agreed
/// price, the advance, the balance at move-in, and the deadline in Boston and
/// local time (NFR-8). The buyer confirms a $0 advance, or passes with no
/// penalty. Either side can cancel later (FR-42). Paying a non-zero advance
/// opens the advance screen (Sprint 4).
class OfferAcceptedScreen extends StatefulWidget {
  /// Creates the screen. Needs an [OfferAcceptedController] above it.
  const OfferAcceptedScreen({super.key});

  @override
  State<OfferAcceptedScreen> createState() => _OfferAcceptedScreenState();
}

class _OfferAcceptedScreenState extends State<OfferAcceptedScreen> {
  /// Keeps the countdown current.
  late final Timer _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _ticker.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = context.watch<OfferAcceptedController>();
    final deal = c.deal;

    if (c.loading) return Scaffold(appBar: AppBar(), body: const LoadingView());
    if (deal == null) {
      return Scaffold(
        appBar: AppBar(),
        body: ErrorRetryView(message: c.error?.message ?? "We couldn't find this deal."),
      );
    }

    final now = c.now();
    final timeZone = context.watch<AuthController>().user?.timeZone ?? '';
    final seller = deal.sellerName.split(' ').first;
    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final (String heading, String detail) = _status(deal, seller, now);

    return Scaffold(
      appBar: AppBar(title: Text(deal.isAwaitingConfirmation ? 'Confirm your item' : 'Your deal')),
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
                      child: SizedBox.square(dimension: 56, child: ItemPhoto(url: deal.itemPhotoUrl)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(deal.itemTitle, style: theme.textTheme.titleMedium),
                          Text(
                            deal.isSameUnit ? 'Stays in your unit' : 'From $seller, carry within the building',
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
            const SizedBox(height: 4),
            Text(detail, style: theme.textTheme.bodyLarge),
            if (deal.isAwaitingConfirmation) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.tertiaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Confirm by ${TimeFormatter.formatDual(deal.confirmBy, timeZone)}. '
                  '${TimeFormatter.formatCountdown(deal.confirmBy, now)}.',
                  style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onTertiaryContainer),
                ),
              ),
            ],
            const SizedBox(height: 16),
            _AmountRow(label: 'Agreed price', cents: deal.agreedPriceCents),
            _AmountRow(
              label: deal.advance.isZero() ? 'Advance (none asked)' : 'Advance $seller asked for',
              cents: deal.advance.requestedCents,
            ),
            const Divider(),
            _AmountRow(label: 'Balance at move-in', cents: deal.balanceCents(), bold: true),
            const SizedBox(height: 12),
            Text(
              'Pay $seller directly. Handoff does not hold, check, or refund any money.',
              style: muted,
            ),
            if (c.error != null) ...[
              const SizedBox(height: 12),
              Semantics(
                liveRegion: true,
                child: Text(c.error!.message, style: TextStyle(color: theme.colorScheme.error)),
              ),
            ],
            if (deal.canCancel() && !deal.isAwaitingConfirmation) ...[
              const SizedBox(height: 16),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(onPressed: c.busy ? null : () => _cancel(context, c, deal), child: const Text('Cancel deal')),
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: c.isBuyer && deal.needsResend
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: PrimaryButton(
                  label: 'Send it again',
                  onPressed: () => context.push(Routes.sendAdvance(deal.id)),
                ),
              ),
            )
          : c.isBuyer && c.windowOpen
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (deal.advance.isZero())
                      PrimaryButton(label: 'Confirm, it\'s mine', loading: c.busy, onPressed: () => _confirm(context, c))
                    else
                      PrimaryButton(
                        label: 'Send the ${MoneyUtils.format(deal.advance.requestedCents)} advance',
                        onPressed: c.busy ? null : () => context.push(Routes.sendAdvance(deal.id)),
                      ),
                    const SizedBox(height: 4),
                    TextButton(onPressed: c.busy ? null : () => _pass(context, c), child: const Text('Pass on this item')),
                    Text('No penalty. The item reopens to everyone in the building.', style: muted, textAlign: TextAlign.center),
                  ],
                ),
              ),
            )
          : null,
    );
  }

  static (String, String) _status(Deal deal, String seller, DateTime now) => switch (deal.status) {
        DealStatus.awaitingConfirmation when deal.isOverdue(now) => (
            "Time's up",
            'The deadline passed, so the item went back to $seller.',
          ),
        DealStatus.awaitingConfirmation => (
            '$seller accepted your ${MoneyUtils.format(deal.agreedPriceCents)} request',
            deal.advance.isZero()
                ? 'No advance needed. Confirm and the item is yours.'
                : 'Pay the advance outside the app to keep the item.',
          ),
        DealStatus.advancePending when deal.needsResend => (
            "$seller didn't get the advance",
            'Check your payment app, then send it again.',
          ),
        DealStatus.advancePending => ('Advance sent', 'Waiting for $seller to confirm they got it.'),
        DealStatus.sold || DealStatus.checked => ('The item is yours', 'Pay the balance after you check it on move-in day.'),
        DealStatus.completed => ('Handoff complete', 'This item is paid for.'),
        DealStatus.passed => ('You passed on this item', 'It is listed again for everyone in the building.'),
        DealStatus.timedOut => ("Time's up", 'The deadline passed, so the item went back to $seller.'),
        DealStatus.cancelled => ('This deal was cancelled', 'Any money already paid is settled between you and $seller.'),
      };

  static Future<void> _confirm(BuildContext context, OfferAcceptedController c) async {
    if (await c.confirm() && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("It's yours. It is on your list in My items.")));
    }
  }

  static Future<void> _pass(BuildContext context, OfferAcceptedController c) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Pass on this item?'),
        content: const Text('The item is listed again for everyone in the building. There is no penalty.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep it')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Pass')),
        ],
      ),
    );
    if (confirmed == true && await c.pass() && context.mounted) {
      context.go(Routes.myItemsTab(selling: false));
    }
  }

  static Future<void> _cancel(BuildContext context, OfferAcceptedController c, Deal deal) async {
    final reason = await showCancelDealDialog(context, otherName: deal.sellerName, deal: deal);
    if (reason == null || !context.mounted) return;
    await c.cancel(reason.isEmpty ? null : reason);
  }
}

class _AmountRow extends StatelessWidget {
  const _AmountRow({required this.label, required this.cents, this.bold = false});

  final String label;
  final int cents;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = bold ? theme.textTheme.titleMedium : theme.textTheme.bodyLarge;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(MoneyUtils.format(cents), style: style),
        ],
      ),
    );
  }
}
