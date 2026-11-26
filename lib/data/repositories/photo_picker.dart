import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/errors/app_exception.dart';
import '../models/photo.dart';

enum PhotoSource { camera, gallery }

/// Takes or picks photos on the phone (FR-8). Wrapped so screens and
/// controllers can be tested without the camera.
abstract interface class PhotoPicker {
  /// Up to [limit] photos. Empty if the user cancels.
  Future<List<LocalPhoto>> pick(PhotoSource source, {int limit = 1});
}

class DevicePhotoPicker implements PhotoPicker {
  DevicePhotoPicker([ImagePicker? picker]) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  // Big enough to see wear and scratches, small enough to upload fast on move-out week Wi-Fi.
  static const double _maxSide = 1600;
  static const int _quality = 80;

  @override
  Future<List<LocalPhoto>> pick(PhotoSource source, {int limit = 1}) async {
    if (limit < 1) return const [];
    try {
      final files = switch (source) {
        PhotoSource.camera => [
            ?await _picker.pickImage(
              source: ImageSource.camera,
              maxWidth: _maxSide,
              maxHeight: _maxSide,
              imageQuality: _quality,
            ),
          ],
        PhotoSource.gallery =>
          await _picker.pickMultiImage(maxWidth: _maxSide, maxHeight: _maxSide, imageQuality: _quality, limit: limit),
      };
      return [
        for (final file in files.take(limit))
          LocalPhoto(path: file.path, bytes: await file.readAsBytes(), mimeType: file.mimeType ?? 'image/jpeg'),
      ];
    } on PlatformException catch (e) {
      final camera = source == PhotoSource.camera;
      throw AppException(
        camera
            ? 'Allow camera access in Settings to take photos.'
            : 'Allow photo access in Settings to choose photos.',
        kind: AppErrorKind.permission,
        cause: e,
      );
    }
  }
}
