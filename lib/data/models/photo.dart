// Model: Photo, PhotoKind, LocalPhoto. Listing photos and move-in photos (FR-8, FR-26).

import 'dart:typed_data';

/// Why a photo was taken.
enum PhotoKind {
  /// Added by the seller while listing or editing an item.
  listing,

  /// Added by the seller because a buyer asked for more photos (FR-12).
  requested,

  /// Taken by the buyer during the move-in check (FR-26).
  moveIn;

  /// The kind stored as [name], or [listing] if it is missing or unknown.
  static PhotoKind fromName(String? name) => values.firstWhere((k) => k.name == name, orElse: () => listing);
}

/// A photo saved in Cloud Storage. [url] is what screens load; [storagePath]
/// is kept so the file can be deleted with its item.
class Photo {
  /// Creates a record of an uploaded photo.
  Photo({
    required this.id,
    required this.url,
    required this.storagePath,
    required this.uploadedBy,
    required this.takenAt,
    this.kind = PhotoKind.listing,
    this.order = 0,
  });

  /// A unique id for this photo.
  final String id;
  /// The download URL that screens load.
  final String url;
  /// Where the file is in Cloud Storage, used to delete it.
  final String storagePath;
  /// The user id of whoever uploaded it.
  final String uploadedBy;
  /// Why the photo was taken.
  final PhotoKind kind;

  /// Position in the item's photo strip. The first photo is the cover.
  int order;
  /// When the photo was uploaded, used as its timestamp.
  final DateTime takenAt;

  /// The map stored for this photo.
  Map<String, dynamic> toMap() => {
        'id': id,
        'url': url,
        'storagePath': storagePath,
        'uploadedBy': uploadedBy,
        'kind': kind.name,
        'order': order,
        'takenAt': takenAt,
      };

  /// Reads a stored photo.
  factory Photo.fromMap(Map<String, dynamic> data) => Photo(
        id: data['id'] as String? ?? '',
        url: data['url'] as String? ?? '',
        storagePath: data['storagePath'] as String? ?? '',
        uploadedBy: data['uploadedBy'] as String? ?? '',
        kind: PhotoKind.fromName(data['kind'] as String?),
        order: (data['order'] as num?)?.toInt() ?? 0,
        takenAt: (data['takenAt'] as DateTime?)?.toUtc() ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      );
}

/// A photo taken or picked on the phone that isn't uploaded yet. The listing
/// screens keep these until the upload succeeds, so nothing is lost if it fails (NFR-10).
class LocalPhoto {
  /// Creates a photo from a picked or captured file.
  const LocalPhoto({required this.path, required this.bytes, this.mimeType = 'image/jpeg'});

  /// The file's path on the phone.
  final String path;
  /// The image data to upload.
  final Uint8List bytes;
  /// The image type, for example `image/jpeg`.
  final String mimeType;
}
