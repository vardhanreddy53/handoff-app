import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../controllers/my_items_controller.dart';
import 'buying_tab.dart';
import 'selling_tab.dart';

enum MyItemsTab {
  buying,
  selling;

  static MyItemsTab? fromParam(String? value) => switch (value) {
        'buying' => buying,
        'selling' => selling,
        _ => null,
      };
}

/// Wireframe 09. A toggle between Buying and Selling (FR-23). Opens on
/// Selling for someone who is only moving out, unless [initialTab] is given.
class MyItemsScreen extends StatefulWidget {
  const MyItemsScreen({super.key, this.initialTab});

  final MyItemsTab? initialTab;

  @override
  State<MyItemsScreen> createState() => _MyItemsScreenState();
}

class _MyItemsScreenState extends State<MyItemsScreen> {
  MyItemsTab? _chosen;

  @override
  void initState() {
    super.initState();
    _chosen = widget.initialTab;
  }

  @override
  void didUpdateWidget(MyItemsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Opening My items from a link (for example after publishing) switches the tab.
    if (widget.initialTab != null && widget.initialTab != oldWidget.initialTab) _chosen = widget.initialTab;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final myItems = context.watch<MyItemsController>();
    final tab = _chosen ?? (myItems.startOnSelling ? MyItemsTab.selling : MyItemsTab.buying);

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Semantics(header: true, child: Text('My items', style: theme.textTheme.headlineMedium)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: SegmentedButton<MyItemsTab>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: MyItemsTab.buying, label: Text('Buying')),
                  ButtonSegment(value: MyItemsTab.selling, label: Text('Selling')),
                ],
                selected: {tab},
                onSelectionChanged: (s) => setState(() => _chosen = s.first),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(child: tab == MyItemsTab.selling ? const SellingTab() : const BuyingTab()),
          ],
        ),
      ),
    );
  }
}
