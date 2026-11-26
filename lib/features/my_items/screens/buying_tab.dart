import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../controllers/my_items_controller.dart';

/// Items bought, grouped by seller and unit, with the advance paid and the
/// balance due (FR-23). Filled in once deals exist (Sprint 4); until then it
/// explains what will appear here.
class BuyingTab extends StatelessWidget {
  const BuyingTab({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isBuying = context.watch<MyItemsController>().isBuying;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Nothing bought yet', style: theme.textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(
                  'Items you buy show up here, grouped by seller and unit, with the advance paid and the balance due.',
                  style: theme.textTheme.bodyLarge,
                ),
                const SizedBox(height: 12),
                if (isBuying)
                  FilledButton(onPressed: () => context.go(Routes.browse), child: const Text('Go to Browse'))
                else
                  OutlinedButton(
                    onPressed: () => context.push('${Routes.newHandoff}?role=moving-in'),
                    child: const Text("I'm moving in"),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
