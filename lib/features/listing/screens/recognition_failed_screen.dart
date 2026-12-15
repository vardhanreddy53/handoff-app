import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/widgets/item_photo.dart';
import '../../../core/widgets/primary_button.dart';
import '../controllers/listing_controller.dart';
import '../widgets/photo_strip.dart';

/// Shown when the AI couldn't recognize the item. The photos are already
/// saved; the seller can try again or fill in every field by hand (US-3, NFR-10).
class RecognitionFailedScreen extends StatelessWidget {
  /// Creates the screen. Needs a [ListingController] above it.
  const RecognitionFailedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final listing = context.watch<ListingController>();
    final item = listing.item!;
    final photos = item.sortedPhotos;
    final reason = item.aiDraft?.errorMessage;

    return Scaffold(
      appBar: AppBar(title: const Text('Review listing')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            PhotoStrip(
              count: photos.length,
              size: 72,
              photoBuilder: (_, i) => ItemPhoto(url: photos[i].url, semanticLabel: 'Photo ${i + 1}'),
            ),
            const SizedBox(height: 24),
            Icon(Icons.image_search, size: 40, color: theme.colorScheme.primary),
            const SizedBox(height: 12),
            Semantics(
              header: true,
              child: Text("We couldn't recognize this item", style: theme.textTheme.titleLarge),
            ),
            const SizedBox(height: 8),
            Semantics(
              liveRegion: true,
              child: Text(
                [if (reason != null && reason.isNotEmpty) reason, 'Your photos are saved.'].join(' '),
                style: theme.textTheme.bodyLarge,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Try again, or fill in the details yourself.',
              style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            if (listing.error != null) ...[
              const SizedBox(height: 12),
              Text(listing.error!.message, style: TextStyle(color: theme.colorScheme.error)),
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
              PrimaryButton(label: 'Try again', loading: listing.busy, onPressed: listing.retryRecognition),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: listing.busy ? null : listing.fillByHand,
                child: const Text('Fill in by hand'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
