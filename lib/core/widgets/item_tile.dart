import 'package:flutter/material.dart';

import '../../data/models/item.dart';
import 'item_photo.dart';

/// One item as a row: cover photo, title, a short status line, and the price.
/// Used on My items, and can be reused anywhere items are listed.
class ItemTile extends StatelessWidget {
  /// Creates a row for [item].
  const ItemTile({super.key, required this.item, this.subtitle, this.tag, this.onTap});

  /// The item to show.
  final Item item;

  /// For example "Listed. Expires Aug 31" or "Draft. Finish it to publish."
  final String? subtitle;

  /// A short label shown under the price, such as "Sold" or "Your unit".
  final String? tag;
  /// Called when the user taps the row.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = item.title.trim().isEmpty ? 'Untitled item' : item.title.trim();
    final price = item.priceLabel;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox.square(dimension: 64, child: ItemPhoto(url: item.coverUrl)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.titleMedium),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (price.isNotEmpty) Text(price, style: theme.textTheme.titleMedium),
                  if (tag != null) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        tag!,
                        style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onPrimaryContainer),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
