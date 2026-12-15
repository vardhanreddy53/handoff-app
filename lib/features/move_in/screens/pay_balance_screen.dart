import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/money_utils.dart';
import '../../../core/widgets/error_retry_view.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../data/models/balance_payment.dart';
import '../controllers/balance_controller.dart';

/// Paying the balances after the move-in check (guide 5.14, FR-28). Each
/// seller with what's owed. The buyer pays outside the app, picks how, and
/// taps "I've paid"; the seller confirms. These buttons only record the
/// method and open no app (FR-29 is Backlog).
class PayBalanceScreen extends StatelessWidget {
  /// Creates the screen for paying the balances.
  const PayBalanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = context.watch<BalanceController>();

    if (c.loading) return Scaffold(appBar: AppBar(title: const Text('Pay balances')), body: const LoadingView());
    if (c.payments.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Pay balances')),
        body: ErrorRetryView(message: c.error?.message ?? 'Nothing to pay yet. Do the move-in check first.'),
      );
    }

    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    return Scaffold(
      appBar: AppBar(title: const Text('Pay balances')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            if (c.allSettled)
              _Banner(
                icon: Icons.celebration_outlined,
                text: 'Your handoff is complete. You can find it in History.',
              )
            else ...[
              Text('Still to pay', style: theme.textTheme.titleSmall),
              Semantics(
                liveRegion: true,
                child: Text(MoneyUtils.format(c.dueCents), style: theme.textTheme.headlineMedium),
              ),
            ],
            const SizedBox(height: 8),
            Text("Pay each seller directly. Handoff doesn't hold or move money. These buttons only record how you paid.",
                style: muted),
            const SizedBox(height: 16),
            for (final p in c.payments) _SellerCard(payment: p),
            if (c.error != null) ...[
              const SizedBox(height: 12),
              Semantics(liveRegion: true, child: Text(c.error!.message, style: TextStyle(color: theme.colorScheme.error))),
            ],
          ],
        ),
      ),
    );
  }
}

class _SellerCard extends StatelessWidget {
  const _SellerCard({required this.payment});

  final BalancePayment payment;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = context.watch<BalanceController>();
    final p = payment;
    final seller = p.sellerName.trim().split(RegExp(r'\s+')).first;
    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final missing = p.lines.where((l) => l.missing).map((l) => l.itemTitle).toList();
    final method = c.methodFor(p);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.sellerName, style: theme.textTheme.titleMedium),
                      Text(p.isSameUnit ? 'Your unit' : p.sellerUnitLabel, style: muted),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(MoneyUtils.format(p.amountCents), style: theme.textTheme.titleLarge),
              ],
            ),
            const SizedBox(height: 4),
            Text(p.lines.map((l) => l.itemTitle).join(', '), style: muted),
            if (missing.isNotEmpty) Text('Missing, taken off: ${missing.join(', ')}', style: muted),
            const SizedBox(height: 8),
            switch (p.status) {
              PaymentStatus.due => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Pay $seller with', style: theme.textTheme.titleSmall),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final m in PaymentMethod.values)
                          ChoiceChip(
                            label: Text(m.label),
                            selected: method == m,
                            onSelected: c.isBusy(p) ? null : (_) => c.chooseMethod(p, m),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: method == null || c.isBusy(p) ? null : () => c.markPaid(p),
                      child: Text(method == null ? 'Pick how you paid' : "I've paid ${MoneyUtils.format(p.amountCents)}"),
                    ),
                  ],
                ),
              PaymentStatus.markedPaid => Text(
                  'You paid${p.method == null ? '' : ' with ${p.method!.label}'}. Waiting for $seller to confirm.',
                  style: theme.textTheme.bodyLarge,
                ),
              PaymentStatus.confirmed => _Done(text: '$seller confirmed. All settled.'),
              PaymentStatus.nothingToPay => const _Done(text: 'Nothing to pay.'),
            },
          ],
        ),
      ),
    );
  }
}

class _Done extends StatelessWidget {
  const _Done({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(Icons.check_circle, color: theme.colorScheme.primary, semanticLabel: 'Done'),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: theme.textTheme.bodyLarge)),
      ],
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: theme.colorScheme.primaryContainer, borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          Icon(icon, color: theme.colorScheme.onPrimaryContainer),
          const SizedBox(width: 12),
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Text(text, style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onPrimaryContainer)),
            ),
          ),
        ],
      ),
    );
  }
}
