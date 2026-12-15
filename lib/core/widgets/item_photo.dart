import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

/// An item photo from Cloud Storage, cropped to fill its box. Shows a plain
/// placeholder while loading, if the photo fails, or when there is no photo.
class ItemPhoto extends StatelessWidget {
  /// Creates a photo box for [url].
  const ItemPhoto({super.key, required this.url, this.semanticLabel});

  /// The photo's download URL. Null or empty shows the placeholder.
  final String? url;

  /// Read by screen readers. Leave null for decorative thumbnails next to a title.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final url = this.url;
    final image = (url == null || url.isEmpty)
        ? const _Placeholder(icon: Icons.chair_outlined)
        : CachedNetworkImage(
            imageUrl: url,
            fit: BoxFit.cover,
            placeholder: (_, _) => const _Placeholder(icon: Icons.chair_outlined),
            errorWidget: (_, _, _) => const _Placeholder(icon: Icons.broken_image_outlined),
          );
    return Semantics(
      image: semanticLabel != null,
      label: semanticLabel,
      excludeSemantics: true,
      child: SizedBox.expand(child: image),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ColoredBox(
      color: scheme.primaryContainer,
      child: Center(child: Icon(icon, color: scheme.onPrimaryContainer)),
    );
  }
}
