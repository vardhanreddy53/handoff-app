import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/widgets/item_photo.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../data/models/item.dart';
import '../controllers/listing_controller.dart';
import '../widgets/item_details_form.dart';
import '../widgets/photo_strip.dart';

/// Wireframe 04. The seller checks each field the AI filled in, picks a
/// condition, and sets a price or marks the item free (FR-9, FR-10).
/// Publish stays disabled until everything is checked ("Confirm 2 fields to publish").
class ReviewDraftScreen extends StatelessWidget {
  /// Creates the review screen. Needs a [ListingController] above it.
  const ReviewDraftScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final listing = context.watch<ListingController>();
    final item = listing.item!;
    final photos = item.sortedPhotos;
    final draft = item.aiDraft;
    final aiFilled = draft != null && !draft.recognitionFailed && draft.fields.isNotEmpty;

    return Scaffold(
      appBar: AppBar(title: const Text('Review listing')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            PhotoStrip(
              count: photos.length,
              total: Item.maxPhotos,
              size: 80,
              photoBuilder: (_, i) => ItemPhoto(url: photos[i].url, semanticLabel: 'Photo ${i + 1}'),
              onAdd: listing.canAddPhoto ? () => _addPhotos(context, listing) : null,
            ),
            const SizedBox(height: 16),
            if (aiFilled && listing.unconfirmedCount > 0) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.tertiaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(Icons.auto_awesome, color: theme.colorScheme.onTertiaryContainer),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'AI filled the yellow fields. Check each one before publishing.',
                        style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onTertiaryContainer),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
            ItemDetailsForm(
              key: ObjectKey(item),
              item: item,
              highlightAi: true,
              enabled: !listing.busy,
              onChanged: listing.edit,
            ),
            if (listing.error != null) ...[
              const SizedBox(height: 12),
              Semantics(
                liveRegion: true,
                child: Text(listing.error!.message, style: TextStyle(color: theme.colorScheme.error)),
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: PrimaryButton(
            label: listing.publishLabel,
            loading: listing.busy,
            onPressed: listing.canPublish ? listing.publish : null,
          ),
        ),
      ),
    );
  }

  static Future<void> _addPhotos(BuildContext context, ListingController listing) async {
    final source = await choosePhotoSource(context);
    if (source != null) await listing.pickPhotos(source);
  }
}
