import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/money_utils.dart';
import '../../../core/widgets/error_retry_view.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../data/models/balance_payment.dart';
import '../controllers/balance_controller.dart';

/// The seller's side of one balance after the buyer's move-in check (FR-26,
/// FR-28): what was missing or didn't match, and "Yes, I got it" once the
/// buyer says they paid. Confirming completes those deals.
class ConfirmBalanceScreen extends StatelessWidget {
  /// Creates the seller's balance screen.
  const ConfirmBalanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = context.watch<ConfirmBalanceController>();
    final p = c.payment;

    if (c.loading) return Scaffold(appBar: AppBar(title: const Text('Balance')), body: const LoadingView());
    if (p == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Balance')),
        body: ErrorRetryView(message: c.error?.message ?? "We couldn't find this balance."),
      );
    }

    final buyer = p.buyerName.trim().split(RegExp(r'\s+')).first;
    final amount = MoneyUtils.format(p.amountCents);
    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final (String heading, String body) = switch (p.status) {
      PaymentStatus.due => ('$buyer owes you $amount', '$buyer checked the items. They pay you directly, then mark it paid.'),
      PaymentStatus.markedPaid => (
          "Did you get $buyer's $amount?",
          '$buyer says they paid${p.method == null ? '' : ' with ${p.method!.label}'}. Check your payment app before you confirm.',
        ),
      PaymentStatus.confirmed => ('All settled', 'You confirmed $buyer paid $amount. This handoff is complete.'),
      PaymentStatus.nothingToPay => ('Nothing to pay', '$buyer has nothing left to pay you.'),
    };

    return Scaffold(
      appBar: AppBar(title: const Text('Balance')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Semantics(header: true, liveRegion: true, child: Text(heading, style: theme.textTheme.titleLarge)),
            const SizedBox(height: 4),
            Text(body, style: theme.textTheme.bodyLarge),
            const SizedBox(height: 16),
            Text('MOVE-IN CHECK', style: theme.textTheme.labelLarge),
            const SizedBox(height: 8),
            for (final l in p.lines)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  l.missing ? Icons.remove_circle_outline : (l.mismatch ? Icons.error_outline : Icons.check_circle_outline),
                  color: l.missing || l.mismatch ? theme.colorScheme.error : theme.colorScheme.primary,
                ),
                title: Text(l.itemTitle),
                subtitle: Text(
                  l.missing
                      ? 'Missing. Taken off the balance.'
                      : l.mismatch
                          ? "Doesn't match the photos${l.note == null ? '' : ': "${l.note}"'}. Balance unchanged."
                          : 'Here and matches the photos.',
                ),
                trailing: Text(MoneyUtils.format(l.amountCents)),
              ),
            const SizedBox(height: 8),
            Text("Handoff doesn't hold, check, or refund money. Settle any advance for missing items between you.",
                style: muted),
            if (c.error != null) ...[
              const SizedBox(height: 12),
              Semantics(liveRegion: true, child: Text(c.error!.message, style: TextStyle(color: theme.colorScheme.error))),
            ],
          ],
        ),
      ),
      bottomNavigationBar: c.canConfirm || c.busy
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: PrimaryButton(label: 'Yes, I got it', loading: c.busy, onPressed: () => _confirm(context, c)),
              ),
            )
          : null,
    );
  }

  static Future<void> _confirm(BuildContext context, ConfirmBalanceController c) async {
    if (await c.confirm() && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Confirmed. This handoff is complete.')));
    }
  }
}
