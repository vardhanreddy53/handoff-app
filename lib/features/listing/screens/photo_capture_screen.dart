import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/widgets/primary_button.dart';
import '../../../data/models/item.dart';
import '../../../data/repositories/photo_picker.dart';
import '../controllers/listing_controller.dart';
import '../widgets/photo_strip.dart';

/// Step 1 of listing: take or choose up to five photos of one item (FR-8).
/// "Next: review item" uploads them and drafts the listing (FR-9).
class PhotoCaptureScreen extends StatelessWidget {
  /// Creates the photo step. Needs a [ListingController] above it.
  const PhotoCaptureScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final listing = context.watch<ListingController>();
    final photos = listing.photos;
    final canAdd = listing.canAddPhoto;

    return Scaffold(
      appBar: AppBar(
        leading: CloseButton(onPressed: () => Navigator.of(context).maybePop()),
        title: const Text('Add item'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            if (listing.placeLabel.isNotEmpty) ...[
              Text(
                'Listing at ${listing.placeLabel}',
                style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 12),
            ],
            Semantics(
              header: true,
              child: Text('Add up to ${Item.maxPhotos} photos', style: theme.textTheme.titleLarge),
            ),
            const SizedBox(height: 12),
            Card(
              color: theme.colorScheme.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Icon(Icons.crop_free, color: theme.colorScheme.onPrimaryContainer),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Fit the whole item in the frame. Add a close-up of any wear.',
                        style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onPrimaryContainer),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            PhotoStrip(
              count: photos.length,
              total: Item.maxPhotos,
              photoBuilder: (_, i) => Image.memory(
                photos[i].bytes,
                fit: BoxFit.cover,
                semanticLabel: 'Photo ${i + 1}',
                errorBuilder: (_, _, _) => ColoredBox(
                  color: theme.colorScheme.primaryContainer,
                  child: const Icon(Icons.image_outlined),
                ),
              ),
              onAdd: canAdd ? () => _add(context, listing) : null,
              onRemove: listing.busy ? null : listing.removePhoto,
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: canAdd ? () => listing.pickPhotos(PhotoSource.camera) : null,
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: const Text('Take photo'),
                ),
                OutlinedButton.icon(
                  onPressed: canAdd ? () => listing.pickPhotos(PhotoSource.gallery) : null,
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Choose from gallery'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${photos.length} of ${Item.maxPhotos} photos',
              style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            if (listing.error != null) ...[
              const SizedBox(height: 12),
              Semantics(
                liveRegion: true,
                child: Text(listing.error!.message, style: TextStyle(color: theme.colorScheme.error)),
              ),
            ],
            if (listing.modelDownloadPercent case final percent?) ...[
              const SizedBox(height: 20),
              _ModelDownload(percent: percent),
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
              if (listing.busy && photos.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      'Uploading your photos and drafting the listing…',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                ),
              PrimaryButton(
                label: 'Next: review item',
                loading: listing.busy && photos.isNotEmpty,
                onPressed: listing.canDraft ? listing.createDraft : null,
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Future<void> _add(BuildContext context, ListingController listing) async {
    final source = await choosePhotoSource(context);
    if (source != null) await listing.pickPhotos(source);
  }
}

/// The one-time download of the on-device drafting model (FR-9). Drafting
/// still works meanwhile, with a title and category but no description.
class _ModelDownload extends StatelessWidget {
  const _ModelDownload({required this.percent});

  final int percent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      container: true,
      label: 'Getting the item recognizer ready, $percent percent',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Getting the item recognizer ready: $percent%', style: theme.textTheme.bodyMedium),
          const SizedBox(height: 6),
          LinearProgressIndicator(value: percent / 100),
          const SizedBox(height: 6),
          Text(
            'This happens once. You can keep going: drafts made before it finishes leave the description to you.',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
