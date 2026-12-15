import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/utils/money_utils.dart';
import '../../../core/utils/time_formatter.dart';
import '../../../core/widgets/error_retry_view.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../data/models/balance_payment.dart';
import '../../../data/models/deal.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../requests/widgets/amount_sheet.dart';
import '../controllers/advance_controller.dart';

/// Wireframe 08. The buyer pays the advance outside the app, picks how they
/// paid, and taps "I've sent $10" before the deadline (FR-20, FR-21). The
/// buttons only record the method; nothing opens Venmo or Zelle (FR-22).
/// The buyer can also ask for a different amount, or pass.
class SendAdvanceScreen extends StatefulWidget {
  /// Creates the buyer's advance screen.
  const SendAdvanceScreen({super.key});

  @override
  State<SendAdvanceScreen> createState() => _SendAdvanceScreenState();
}

class _SendAdvanceScreenState extends State<SendAdvanceScreen> {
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
    final c = context.watch<AdvanceController>();
    final deal = c.deal;

    if (c.loading) return Scaffold(appBar: AppBar(), body: const LoadingView());
    if (deal == null) {
      return Scaffold(appBar: AppBar(), body: ErrorRetryView(message: c.error?.message ?? "We couldn't find this deal."));
    }

    final timeZone = context.watch<AuthController>().user?.timeZone ?? '';
    final now = c.now();
    final seller = _first(deal.sellerName, 'the seller');
    final advance = MoneyUtils.format(deal.advance.requestedCents);
    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final resend = deal.needsResend;
    final change = deal.advance.changeRequestedCents;

    return Scaffold(
      appBar: AppBar(title: const Text('Send an advance')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            _Banner(
              icon: Icons.check_circle_outline,
              color: theme.colorScheme.primaryContainer,
              onColor: theme.colorScheme.onPrimaryContainer,
              title: '$seller accepted your ${MoneyUtils.format(deal.agreedPriceCents)} request',
              body: '${deal.itemTitle}. ${deal.isSameUnit ? 'Stays in your unit.' : 'Carry within the building.'}',
            ),
            const SizedBox(height: 12),
            if (resend)
              _Banner(
                icon: Icons.error_outline,
                color: theme.colorScheme.tertiaryContainer,
                onColor: theme.colorScheme.onTertiaryContainer,
                title: "$seller didn't get the advance",
                body: 'Check your payment app, then send it again.',
              )
            else
              _Banner(
                icon: Icons.schedule,
                color: theme.colorScheme.tertiaryContainer,
                onColor: theme.colorScheme.onTertiaryContainer,
                title: 'Confirm by ${TimeFormatter.formatDual(deal.confirmBy, timeZone)}',
                body: '${TimeFormatter.formatCountdown(deal.confirmBy, now)}.',
              ),
            const SizedBox(height: 12),
            Text(
              'An advance is a small payment you and $seller agree on. It shows you are a real buyer. '
              'It can be \$0 or the full price.',
              style: muted,
            ),
            const SizedBox(height: 16),
            _Row(label: 'Agreed price', value: MoneyUtils.format(deal.agreedPriceCents)),
            _Row(label: 'Advance $seller asked for', value: advance),
            if (change != null)
              Text('You asked for ${MoneyUtils.format(change)} instead. Waiting for $seller.', style: muted)
            else if (c.canChangeAmount)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(onPressed: () => _askToChange(context, c, deal), child: const Text('Ask to change')),
              ),
            const Divider(),
            _Row(label: 'Balance at move-in', value: MoneyUtils.format(deal.balanceCents()), bold: true),
            const SizedBox(height: 16),
            Semantics(header: true, child: Text('Pay $seller with', style: theme.textTheme.titleSmall)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in PaymentMethod.values)
                  ChoiceChip(
                    label: Text(m.label),
                    selected: c.method == m,
                    onSelected: c.busy ? null : (_) => c.chooseMethod(m),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, size: 18, color: theme.colorScheme.onSurfaceVariant),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    "Pay $seller directly. Handoff doesn't hold, check, or refund advances. "
                    'These buttons only record how you paid.',
                    style: muted,
                  ),
                ),
              ],
            ),
            if (c.error != null) ...[
              const SizedBox(height: 12),
              Semantics(liveRegion: true, child: Text(c.error!.message, style: TextStyle(color: theme.colorScheme.error))),
            ],
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PrimaryButton(
                label: c.method == null
                    ? 'Pick how you paid'
                    : resend
                        ? "I've sent $advance again"
                        : "I've sent $advance",
                loading: c.busy,
                onPressed: c.canMarkSent && c.method != null ? () => _markSent(context, c) : null,
              ),
              if (!resend && deal.isAwaitingConfirmation) ...[
                const SizedBox(height: 4),
                TextButton(onPressed: c.busy ? null : () => _pass(context, c), child: const Text('Pass on this item')),
                Text('No penalty. The item reopens to everyone in the building.', style: muted, textAlign: TextAlign.center),
              ],
            ],
          ),
        ),
      ),
    );
  }

  static String _first(String name, String fallback) {
    final first = name.trim().split(RegExp(r'\s+')).first;
    return first.isEmpty ? fallback : first;
  }

  static Future<void> _markSent(BuildContext context, AdvanceController c) async {
    if (await c.markSent() && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Marked as sent. ${_first(c.deal?.sellerName ?? '', 'The seller')} will check and confirm.')),
      );
      context.pop();
    }
  }

  static Future<void> _askToChange(BuildContext context, AdvanceController c, Deal deal) async {
    final seller = _first(deal.sellerName, 'the seller');
    final result = await AmountSheet.show(
      context,
      AmountSheet(
        title: 'Ask to change the advance',
        subtitle: '$seller asked for ${MoneyUtils.format(deal.advance.requestedCents)}',
        amountLabel: 'Advance you suggest',
        maxCents: deal.agreedPriceCents,
        messageHint: 'Why? (optional)',
        notes: ['$seller decides. Your deadline stays the same.'],
        confirmLabel: (cents) => cents == null ? 'Ask $seller' : 'Ask for ${MoneyUtils.format(cents)}',
      ),
    );
    if (result != null && await c.requestChange(result.cents, result.message) && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Asked $seller to change the advance.')));
    }
  }

  static Future<void> _pass(BuildContext context, AdvanceController c) async {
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
}

class _Banner extends StatelessWidget {
  const _Banner({required this.icon, required this.color, required this.onColor, required this.title, required this.body});

  final IconData icon;
  final Color color;
  final Color onColor;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(12)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: onColor),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleSmall?.copyWith(color: onColor)),
                const SizedBox(height: 2),
                Text(body, style: theme.textTheme.bodyMedium?.copyWith(color: onColor)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value, this.bold = false});

  final String label;
  final String value;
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
          Text(value, style: style),
        ],
      ),
    );
  }
}
