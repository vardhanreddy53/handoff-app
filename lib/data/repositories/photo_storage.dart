import 'dart:async';
import 'dart:typed_data';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:uuid/uuid.dart';

import '../../core/errors/app_exception.dart';
import '../models/photo.dart';

/// Cloud Storage uploads for listing and move-in photos (FR-8, FR-26).
abstract interface class PhotoStorage {
  /// Uploads [photo] into [folder] and returns the saved [Photo].
  Future<Photo> upload(
    LocalPhoto photo, {
    required String folder,
    required String uploadedBy,
    PhotoKind kind = PhotoKind.listing,
    int order = 0,
  });

  /// The file's bytes, for example to run recognition again on saved photos.
  Future<Uint8List> download(String storagePath);

  /// Deletes the file at [storagePath]. A file that is already gone is not an error.
  Future<void> delete(String storagePath);
}

/// Folder for a seller's listing photos. Storage rules let only people at the
/// address read it, and only the seller write to it (NFR-3).
String listingPhotoFolder(String addressId, String userId) => 'photos/$addressId/$userId';

/// [PhotoStorage] on Firebase Cloud Storage. Uploads and downloads give up
/// after 60 seconds and throw an [AppException].
class FirebasePhotoStorage implements PhotoStorage {
  /// Creates the storage. [clock] sets the photo time in tests.
  FirebasePhotoStorage(this._storage, {DateTime Function()? clock})
      : _now = clock ?? (() => DateTime.now().toUtc());

  final FirebaseStorage _storage;
  final DateTime Function() _now;

  static const Duration _timeout = Duration(seconds: 60);
  static const int _maxDownloadBytes = 10 * 1024 * 1024;

  @override
  Future<Photo> upload(
    LocalPhoto photo, {
    required String folder,
    required String uploadedBy,
    PhotoKind kind = PhotoKind.listing,
    int order = 0,
  }) async {
    final id = const Uuid().v4();
    final path = '$folder/$id.jpg';
    final ref = _storage.ref(path);
    try {
      await ref.putData(photo.bytes, SettableMetadata(contentType: photo.mimeType)).timeout(_timeout);
      final url = await ref.getDownloadURL().timeout(_timeout);
      return Photo(id: id, url: url, storagePath: path, uploadedBy: uploadedBy, kind: kind, order: order, takenAt: _now());
    } on TimeoutException catch (e) {
      throw AppException("Your photo didn't upload. Check your connection and try again.",
          kind: AppErrorKind.network, cause: e);
    } on FirebaseException catch (e) {
      throw _map(e, "Your photo didn't upload. Check your connection and try again.");
    }
  }

  @override
  Future<Uint8List> download(String storagePath) async {
    try {
      final bytes = await _storage.ref(storagePath).getData(_maxDownloadBytes).timeout(_timeout);
      if (bytes == null) throw const AppException("We couldn't find this photo.", kind: AppErrorKind.notFound);
      return bytes;
    } on TimeoutException catch (e) {
      throw AppException("We couldn't load your photos. Check your connection.", kind: AppErrorKind.network, cause: e);
    } on FirebaseException catch (e) {
      throw _map(e, "We couldn't load your photos. Check your connection.");
    }
  }

  @override
  Future<void> delete(String storagePath) async {
    try {
      await _storage.ref(storagePath).delete();
    } on FirebaseException catch (e) {
      // Already gone is fine.
      if (e.code != 'object-not-found') throw _map(e, "We couldn't delete this photo. Try again.");
    }
  }

  static AppException _map(FirebaseException e, String message) => switch (e.code) {
        'unauthorized' || 'unauthenticated' =>
          AppException("You can't change photos here.", kind: AppErrorKind.permission, cause: e),
        'object-not-found' => AppException("We couldn't find this photo.", kind: AppErrorKind.notFound, cause: e),
        _ => AppException(message, kind: AppErrorKind.network, cause: e),
      };
}
