import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:google_mlkit_image_labeling/google_mlkit_image_labeling.dart';
import 'package:google_mlkit_object_detection/google_mlkit_object_detection.dart';

/// One thing ML Kit saw in a photo, such as "Couch" at 0.91.
class SeenLabel {
  /// Creates a label with its name and how sure ML Kit is.
  const SeenLabel(this.text, this.confidence);

  /// The label's name, such as "Couch".
  final String text;

  /// From 0 to 1, as reported by ML Kit.
  final double confidence;

  @override
  String toString() => '$text (${confidence.toStringAsFixed(2)})';
}

/// What ML Kit found in one photo of an item (FR-9).
class Sighting {
  /// Creates a result for one photo.
  const Sighting({required this.objectFound, this.labels = const []});

  /// Object detection found a main object in the photo.
  final bool objectFound;

  /// Image labels for the object (or the whole photo), most likely first.
  final List<SeenLabel> labels;
}

/// Finds the item in a photo and names it, on the phone. Wrapped so the
/// vision service can be tested without ML Kit.
abstract interface class ItemDetector {
  /// Looks at one JPEG photo and returns what it found.
  Future<Sighting> look(Uint8List jpeg);
}

/// ML Kit on the phone: object detection finds the main object, and image
/// labeling names it from about 400 everyday labels. Both models ship with the
/// app, so this works offline and costs nothing per photo.
class MlKitItemDetector implements ItemDetector {
  /// Creates the detector. [objects] and [labeler] can be replaced in tests.
  MlKitItemDetector({ObjectDetector? objects, ImageLabeler? labeler})
      : _objects = objects ??
            ObjectDetector(
              options: ObjectDetectorOptions(
                mode: DetectionMode.single,
                classifyObjects: false,
                multipleObjects: false,
              ),
            ),
        _labeler = labeler ?? ImageLabeler(options: ImageLabelerOptions(confidenceThreshold: minConfidence));

  /// Labels below this are too unsure to be worth passing on.
  static const double minConfidence = 0.5;

  /// Room around the detected object, as a share of its size, so the crop keeps its edges.
  static const double _padding = 0.1;

  final ObjectDetector _objects;
  final ImageLabeler _labeler;

  @override
  Future<Sighting> look(Uint8List jpeg) async {
    // ML Kit reads images from files; raw bytes would need camera metadata.
    final dir = await Directory.systemTemp.createTemp('handoff_vision');
    try {
      final photo = File('${dir.path}/photo.jpg');
      await photo.writeAsBytes(jpeg, flush: true);
      final objects = await _objects.processImage(InputImage.fromFilePath(photo.path));
      final labels = await _labeler.processImage(InputImage.fromFilePath(photo.path));

      // Label the object on its own too: a desk in a full room photo is
      // easier to name once the bed and the window are cropped away.
      final cropLabels = <ImageLabel>[];
      if (objects.isNotEmpty) {
        final crop = await _crop(jpeg, objects.first.boundingBox);
        if (crop != null) {
          final cropFile = File('${dir.path}/crop.png');
          await cropFile.writeAsBytes(crop, flush: true);
          cropLabels.addAll(await _labeler.processImage(InputImage.fromFilePath(cropFile.path)));
        }
      }

      return Sighting(
        objectFound: objects.isNotEmpty,
        labels: mergeLabels([
          for (final l in [...cropLabels, ...labels]) SeenLabel(l.label, l.confidence),
        ]),
      );
    } finally {
      await dir.delete(recursive: true);
    }
  }

  /// The photo cut down to [box] plus some padding, as a PNG. Null if the box
  /// is empty or the photo can't be decoded.
  static Future<Uint8List?> _crop(Uint8List jpeg, ui.Rect box) async {
    try {
      final codec = await ui.instantiateImageCodec(jpeg);
      final image = (await codec.getNextFrame()).image;
      final bounds = ui.Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());
      final area = box.inflate(box.shortestSide * _padding).intersect(bounds);
      if (area.isEmpty || area.width < 32 || area.height < 32) return null;

      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawImageRect(image, area, ui.Rect.fromLTWH(0, 0, area.width, area.height), ui.Paint());
      final cropped = await recorder.endRecording().toImage(area.width.round(), area.height.round());
      final png = await cropped.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      cropped.dispose();
      return png?.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }

  /// Keeps each label once, at its highest confidence, most likely first.
  static List<SeenLabel> mergeLabels(Iterable<SeenLabel> labels) {
    final best = <String, SeenLabel>{};
    for (final l in labels) {
      final key = l.text.toLowerCase();
      if ((best[key]?.confidence ?? -1) < l.confidence) best[key] = l;
    }
    return best.values.toList()..sort((a, b) => b.confidence.compareTo(a.confidence));
  }
}
