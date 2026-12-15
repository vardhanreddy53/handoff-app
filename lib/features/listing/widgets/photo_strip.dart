import 'package:flutter/material.dart';

import '../../../data/repositories/photo_picker.dart';

/// A row of square photo thumbnails with empty slots, up to [total] (FR-8).
/// Wraps onto a second line when the screen is narrow or text is large.
class PhotoStrip extends StatelessWidget {
  /// Creates a strip of [count] photos, each [size] wide.
  const PhotoStrip({
    super.key,
    required this.count,
    required this.photoBuilder,
    this.total = 0,
    this.onAdd,
    this.onRemove,
    this.size = 96,
  });

  /// How many photos to show.
  final int count;
  /// Builds the photo at each index.
  final Widget Function(BuildContext context, int index) photoBuilder;

  /// Total slots, including empty ones. Extra empty slots are drawn only when [onAdd] is set.
  final int total;

  /// Tapping the first empty slot. Null hides the empty slots.
  final VoidCallback? onAdd;

  /// Null hides the remove buttons.
  final void Function(int index)? onRemove;
  /// The width and height of each square, in logical pixels.
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final empty = onAdd == null ? 0 : (total - count).clamp(0, total);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var i = 0; i < count; i++)
          SizedBox.square(
            dimension: size,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ClipRRect(borderRadius: BorderRadius.circular(12), child: photoBuilder(context, i)),
                if (onRemove != null)
                  // Inside the photo, so the whole 48 × 48 tap target can be tapped (NFR-6).
                  Positioned(
                    top: 0,
                    right: 0,
                    child: IconButton(
                      tooltip: 'Remove photo ${i + 1}',
                      onPressed: () => onRemove!(i),
                      icon: CircleAvatar(
                        radius: 14,
                        backgroundColor: scheme.surface,
                        child: Icon(Icons.close, size: 18, color: scheme.onSurface),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        for (var i = 0; i < empty; i++)
          SizedBox.square(
            dimension: size,
            child: i == 0
                ? Semantics(
                    button: true,
                    label: 'Add a photo, ${total - count} left',
                    excludeSemantics: true,
                    child: InkWell(
                      onTap: onAdd,
                      borderRadius: BorderRadius.circular(12),
                      child: _Slot(color: scheme.primary, child: Icon(Icons.add_a_photo_outlined, color: scheme.primary)),
                    ),
                  )
                : ExcludeSemantics(child: _Slot(color: scheme.outline)),
          ),
      ],
    );
  }
}

class _Slot extends StatelessWidget {
  const _Slot({required this.color, this.child});

  final Color color;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.6), width: 1.5),
      ),
      child: Center(child: child),
    );
  }
}

/// Asks whether to take a photo or choose from the gallery. Null if dismissed.
Future<PhotoSource?> choosePhotoSource(BuildContext context) {
  return showModalBottomSheet<PhotoSource>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Take photo'),
            onTap: () => Navigator.pop(context, PhotoSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Choose from gallery'),
            onTap: () => Navigator.pop(context, PhotoSource.gallery),
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}
