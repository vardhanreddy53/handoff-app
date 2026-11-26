import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/utils/time_formatter.dart';
import '../../../core/widgets/initials_avatar.dart';
import '../../../core/widgets/item_photo.dart';
import '../../../data/models/item.dart';
import '../../../data/models/request.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../requests/controllers/buyer_request_controller.dart';
import '../../requests/widgets/my_request_panel.dart';
import '../controllers/item_detail_controller.dart';

/// Wireframe 06. Photos, title, price, condition, unit, seller, and what the
/// buyer can do next (FR-14, FR-12).
///
/// Buy and Offer a price open the request sheet, and the buyer's request
/// shows at the bottom once sent (FR-15, [MyRequestPanel]). Message (FR-36)
/// arrives with chat. Needs an [ItemDetailController] and a
/// [BuyerRequestController] above it.
class ItemDetailScreen extends StatelessWidget {
  const ItemDetailScreen({super.key, required this.ownUnitId});

  /// The unit the buyer is moving into, to tag items that stay in their room.
  final String? ownUnitId;

  Future<void> _askForPhotos(BuildContext context, ItemDetailController detail) async {
    final note = await showDialog<String>(context: context, builder: (_) => const _PhotoNoteDialog());
    if (note == null || !context.mounted) return;
    final ok = await detail.askForMorePhotos(note: note);
    if (!context.mounted) return;
    final sellerName = detail.seller?.name.split(' ').first ?? 'The seller';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok
            ? "Asked for more photos. We'll tell you when $sellerName adds them."
            : detail.error?.message ?? "We couldn't send that. Try again."),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final detail = context.watch<ItemDetailController>();
    final theme = Theme.of(context);
    final item = detail.item;

    if (detail.loading) {
      return Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator()));
    }
    if (detail.gone || item == null) {
      // An accepted item is hidden from Browse, but not from the buyer it was accepted for (FR-18).
      final mine = context.watch<BuyerRequestController>().request;
      final dealId = mine?.dealId;
      if (dealId != null && (mine!.status == RequestStatus.accepted || mine.status == RequestStatus.confirmed)) {
        return Scaffold(
          appBar: AppBar(),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Your request was accepted.', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Text('The item is held for you.', style: theme.textTheme.bodyLarge),
                  const SizedBox(height: 16),
                  FilledButton(onPressed: () => context.push(Routes.deal(dealId)), child: const Text('Open your deal')),
                ],
              ),
            ),
          ),
        );
      }
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('This item is no longer available.', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                Text('It may have been sold or taken down.', style: theme.textTheme.bodyLarge),
                const SizedBox(height: 16),
                FilledButton(onPressed: () => context.pop(), child: const Text('Back to Browse')),
              ],
            ),
          ),
        ),
      );
    }

    final seller = detail.seller;
    final sellerName = seller?.name ?? 'Seller';
    final sellerFirst = sellerName.split(' ').first;
    final ownUnit = item.unitId == ownUnitId;
    final timeZone = context.watch<AuthController>().user?.timeZone ?? '';
    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);

    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            _PhotoCarousel(item: item),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Semantics(header: true, child: Text(item.title, style: theme.textTheme.headlineSmall)),
                ),
                const SizedBox(width: 12),
                Text(
                  item.priceLabel,
                  style: theme.textTheme.headlineSmall?.copyWith(color: theme.colorScheme.primary),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (item.condition != null) Chip(label: Text('${item.condition!.label} condition')),
                Chip(
                  label: Text(ownUnit ? 'In your unit' : '${item.unitLabel}. Carry within the building'),
                  backgroundColor: ownUnit ? theme.colorScheme.primaryContainer : null,
                ),
              ],
            ),
            if (item.description.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(item.description.trim(), style: theme.textTheme.bodyLarge),
            ],
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    InitialsAvatar(name: sellerName, radius: 24),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(sellerName, style: theme.textTheme.titleMedium),
                              if (seller?.verified ?? false)
                                Text(
                                  'Verified Northeastern',
                                  style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.primary),
                                ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          // NFR-8: Boston time, plus the buyer's own time when it differs.
                          Text('Moving out ${TimeFormatter.formatDual(item.expiresAt, timeZone)}', style: muted),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (!detail.isOwnListing)
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: null, // Chat (FR-36), Sprint 3.
                      icon: const Icon(Icons.chat_bubble_outline),
                      label: Text('Message $sellerFirst'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: detail.askedForPhotos || detail.asking ? null : () => _askForPhotos(context, detail),
                      icon: Icon(detail.askedForPhotos ? Icons.check : Icons.photo_camera_outlined),
                      label: Text(detail.askedForPhotos ? 'Photos asked' : 'More photos'),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
      bottomNavigationBar: detail.isOwnListing
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: MyRequestPanel(item: item, sellerFirstName: seller == null ? '' : sellerFirst),
              ),
            ),
    );
  }
}

/// The item's photos, swipeable, with dots for which one is showing.
class _PhotoCarousel extends StatefulWidget {
  const _PhotoCarousel({required this.item});

  final Item item;

  @override
  State<_PhotoCarousel> createState() => _PhotoCarouselState();
}

class _PhotoCarouselState extends State<_PhotoCarousel> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final photos = widget.item.sortedPhotos;
    final scheme = Theme.of(context).colorScheme;
    final count = photos.isEmpty ? 1 : photos.length;
    return Column(
      children: [
        AspectRatio(
          aspectRatio: 4 / 3,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: PageView.builder(
              itemCount: count,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (_, i) => ItemPhoto(
                url: photos.isEmpty ? null : photos[i].url,
                semanticLabel: 'Photo ${i + 1} of $count of ${widget.item.title}',
              ),
            ),
          ),
        ),
        if (count > 1) ...[
          const SizedBox(height: 8),
          ExcludeSemantics(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < count; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: i == _index ? 18 : 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: i == _index ? scheme.primary : scheme.outline.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Optional note for "More photos", like "the back of the desk". Returns null on cancel.
class _PhotoNoteDialog extends StatefulWidget {
  const _PhotoNoteDialog();

  @override
  State<_PhotoNoteDialog> createState() => _PhotoNoteDialogState();
}

class _PhotoNoteDialogState extends State<_PhotoNoteDialog> {
  final TextEditingController _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Ask for more photos'),
      content: TextField(
        controller: _note,
        maxLength: 200,
        maxLines: 3,
        minLines: 1,
        decoration: const InputDecoration(
          labelText: 'What would you like to see? (optional)',
          hintText: 'For example: the back of the desk',
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(context, _note.text), child: const Text('Send')),
      ],
    );
  }
}
