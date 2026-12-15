import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/utils/time_formatter.dart';
import '../../../core/widgets/error_retry_view.dart';
import '../../../core/widgets/item_photo.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../data/models/item.dart';
import '../../../data/models/photo_request.dart';
import '../controllers/manage_item_controller.dart';
import '../widgets/item_details_form.dart';
import '../widgets/photo_strip.dart';

/// The seller's page for one listed item: change the price, edit details and
/// photos, answer photo requests, or remove it (FR-11, FR-12). Once sold,
/// the price and details are locked.
class ManageItemScreen extends StatelessWidget {
  /// Creates the page. Needs a [ManageItemController] above it.
  const ManageItemScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final manage = context.watch<ManageItemController>();
    final item = manage.item;

    if (manage.loading) {
      return Scaffold(appBar: AppBar(), body: const LoadingView());
    }
    if (item == null) {
      return Scaffold(
        appBar: AppBar(),
        body: ErrorRetryView(
          message: manage.error?.message ?? "We couldn't find this item.",
          secondaryAction: TextButton(
            onPressed: () => context.go(Routes.myItemsTab(selling: true)),
            child: const Text('Back to My items'),
          ),
        ),
      );
    }

    final photos = item.sortedPhotos;
    return Scaffold(
      appBar: AppBar(title: Text(item.title.isEmpty ? 'Item' : item.title)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            _StatusLine(item: item),
            const SizedBox(height: 12),
            if (!item.isDraft && item.status != ItemStatus.removed) ...[
              // Requests, counters, accept, and next in line (FR-16 to FR-19).
              OutlinedButton.icon(
                onPressed: () => context.push(Routes.itemRequests(item.id)),
                icon: const Icon(Icons.forum_outlined),
                label: const Text('See requests'),
              ),
              const SizedBox(height: 8),
              // Each buyer's chat about this item (FR-36).
              OutlinedButton.icon(
                onPressed: () => context.push(Routes.itemChats(item.id)),
                icon: const Icon(Icons.chat_bubble_outline),
                label: const Text('See chats'),
              ),
              const SizedBox(height: 12),
            ],
            if (manage.photoRequests.isNotEmpty && manage.canAddPhoto) ...[
              _PhotoRequestsCard(requests: manage.photoRequests, onAdd: () => _addPhotos(context, manage)),
              const SizedBox(height: 16),
            ],
            if (item.isLocked()) ...[
              _InfoCard(text: "This item is sold. Its price and details can't be changed."),
              const SizedBox(height: 16),
            ] else if (item.hasPendingDeal) ...[
              _InfoCard(text: 'You accepted a request. You can change the item again if the deal falls through.'),
              const SizedBox(height: 16),
            ] else if (!item.isEditable) ...[
              _InfoCard(text: "This item isn't listed anymore."),
              const SizedBox(height: 16),
            ],
            PhotoStrip(
              count: photos.length,
              total: Item.maxPhotos,
              size: 88,
              photoBuilder: (_, i) => ItemPhoto(url: photos[i].url, semanticLabel: 'Photo ${i + 1}'),
              onAdd: manage.canAddPhoto ? () => _addPhotos(context, manage) : null,
              onRemove: manage.canRemovePhoto ? (i) => manage.removePhoto(photos[i].id) : null,
            ),
            const SizedBox(height: 20),
            ItemDetailsForm(
              key: ObjectKey(item),
              item: item,
              enabled: manage.canEdit,
              onChanged: manage.edit,
            ),
            if (manage.error != null) ...[
              const SizedBox(height: 12),
              Semantics(
                liveRegion: true,
                child: Text(manage.error!.message, style: TextStyle(color: theme.colorScheme.error)),
              ),
            ],
            if (manage.dirty) ...[
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(onPressed: manage.discardChanges, child: const Text('Undo changes')),
              ),
            ],
            if (manage.canEdit) ...[
              const SizedBox(height: 16),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: theme.colorScheme.error),
                  onPressed: () => _confirmRemove(context, manage),
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Remove item'),
                ),
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: manage.canEdit || manage.busy
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: PrimaryButton(
                  label: 'Save changes',
                  loading: manage.busy,
                  onPressed: manage.canSave ? () => _save(context, manage) : null,
                ),
              ),
            )
          : null,
    );
  }

  static Future<void> _save(BuildContext context, ManageItemController manage) async {
    final ok = await manage.save();
    if (ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Changes saved.')));
    }
  }

  static Future<void> _addPhotos(BuildContext context, ManageItemController manage) async {
    final source = await choosePhotoSource(context);
    if (source != null) await manage.addPhotos(source);
  }

  static Future<void> _confirmRemove(BuildContext context, ManageItemController manage) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove this item?'),
        content: const Text("Buyers at your address won't see it anymore. This can't be undone."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep it')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Remove')),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    if (await manage.remove() && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Item removed.')));
      context.go(Routes.myItemsTab(selling: true));
    }
  }
}

/// "Listed Aug 20. Expires Aug 31, 6:00 PM Boston."
class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.item});

  final Item item;

  static String label(ItemStatus status) => switch (status) {
        ItemStatus.draft => 'Draft',
        ItemStatus.available => 'Listed',
        ItemStatus.accepted => 'Request accepted',
        ItemStatus.advancePending => 'Advance sent',
        ItemStatus.sold => 'Sold',
        ItemStatus.checked => 'Checked at move-in',
        ItemStatus.completed => 'Completed',
        ItemStatus.expired => 'Expired',
        ItemStatus.hidden => 'Hidden after a report',
        ItemStatus.removed => 'Removed',
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final parts = [
      if (item.publishedAt != null)
        '${label(item.status)} ${TimeFormatter.formatBostonDate(item.publishedAt!)}'
      else
        label(item.status),
      if (item.isAvailable()) 'Expires ${TimeFormatter.formatBostonDate(item.expiresAt, withTime: true)} Boston',
    ];
    return Text(
      parts.join('. '),
      style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(Icons.lock_outline, color: theme.colorScheme.onPrimaryContainer),
            const SizedBox(width: 12),
            Expanded(
              child: Text(text, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onPrimaryContainer)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Buyers asked for more photos (FR-12). Adding photos answers every request.
class _PhotoRequestsCard extends StatelessWidget {
  const _PhotoRequestsCard({required this.requests, required this.onAdd});

  final List<PhotoRequest> requests;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onTertiaryContainer;
    final count = requests.length;
    final notes = requests.map((r) => r.note).whereType<String>().toList();
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            count == 1 ? 'A buyer asked for more photos' : '$count buyers asked for more photos',
            style: theme.textTheme.titleSmall?.copyWith(color: color),
          ),
          for (final note in notes) ...[
            const SizedBox(height: 4),
            Text('"$note"', style: theme.textTheme.bodyMedium?.copyWith(color: color)),
          ],
          const SizedBox(height: 8),
          FilledButton.icon(onPressed: onAdd, icon: const Icon(Icons.add_a_photo_outlined), label: const Text('Add photos')),
        ],
      ),
    );
  }
}
