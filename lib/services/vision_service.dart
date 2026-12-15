import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../data/models/ai_draft.dart';
import '../data/models/item.dart';
import '../data/repositories/draft_writer.dart';
import '../data/repositories/item_detector.dart';

/// Item recognition for listing drafts (FR-9, NFR-2). Off-the-shelf models,
/// with no custom training.
abstract interface class VisionService {
  /// The name of the model that writes drafts, saved with each draft.
  String get modelName;

  /// Gets the drafting model ready ahead of time (a one-time download).
  /// Never throws: drafts still work without it, just with less detail.
  Future<void> prepare();

  /// How far the one-time model download is, from 0 to 100, or null when
  /// nothing is downloading.
  int? get preparePercent;

  /// Each change to [preparePercent].
  Stream<int?> get prepareProgress;

  /// Drafts a title, category, and description from photos of one item.
  /// Returns a failed draft if the item isn't recognized.
  Future<AiDraft> recognizeItem(List<Uint8List> jpegPhotos);
}

/// Recognition on the phone, with no cloud calls:
///
/// 1. ML Kit finds the item in each photo and names it ("Couch", "Wood").
/// 2. Gemma turns those names into a title, a category, and a short
///    description in plain English.
///
/// Until Gemma is downloaded, or if it fails or takes too long, the draft is
/// built from ML Kit's labels alone: a title and a category, and the seller
/// writes the description.
///
/// Gemma never sees the photos, only ML Kit's labels, so it can't know color
/// or wear. The description is always marked "Not sure" for the seller to check.
class OnDeviceVisionService implements VisionService {
  /// Creates the service with ML Kit's detector and the Gemma writer.
  ///
  /// [clock] sets the draft time in tests.
  OnDeviceVisionService({
    required this._detector,
    required this._writer,
    this.writeTimeout = defaultWriteTimeout,
    DateTime Function()? clock,
  }) : _now = clock ?? (() => DateTime.now().toUtc());

  final ItemDetector _detector;
  final DraftWriter _writer;
  final DateTime Function() _now;

  /// Drafts must appear within 5 seconds (NFR-1). Past this, use the labels
  /// instead. Longer than 5 because the first draft also loads the model.
  final Duration writeTimeout;
  /// The [writeTimeout] used when none is given.
  static const Duration defaultWriteTimeout = Duration(seconds: 10);

  /// Enough for the item and its materials; more mostly adds noise.
  static const int maxLabels = 8;

  /// Below "Not sure" (0.7): Gemma writes the description without seeing the photo.
  static const double descriptionConfidence = 0.5;

  /// For a title or category Gemma chose that ML Kit's labels don't back up.
  static const double unbackedConfidence = 0.5;

  /// Recorded on drafts built from ML Kit's labels alone.
  static const String labelsModelName = 'mlkit-image-labeling';

  /// Shown to the seller when the item can't be recognized.
  static const String notRecognizedMessage = "We couldn't tell what this item is.";

  @override
  String get modelName => _writer.modelName;

  @override
  int? get preparePercent => _writer.downloadPercent;

  @override
  Stream<int?> get prepareProgress => _writer.downloadProgress;

  @override
  Future<void> prepare() async {
    try {
      await _writer.prepare();
    } catch (e) {
      debugPrint('Drafting model not ready: $e');
    }
  }

  @override
  Future<AiDraft> recognizeItem(List<Uint8List> jpegPhotos) async {
    // One photo at a time, to keep memory low on older phones.
    final sightings = <Sighting>[];
    for (final photo in jpegPhotos) {
      sightings.add(await _detector.look(photo));
    }
    final labels = usefulLabels(sightings);
    if (labels.isEmpty) return _failed(labelsModelName);
    final guess = guessCategory(labels);

    if (await _writer.isReady()) {
      try {
        final reply = await _writer.write(prompt(labels), schema).timeout(writeTimeout);
        final draft = parseReply(reply, labels: labels, guess: guess, modelName: modelName, now: _now());
        if (draft != null) return draft;
      } catch (e) {
        debugPrint('Gemma draft failed, using labels: $e');
      }
    } else {
      unawaited(prepare());
    }
    return labelDraft(labels, guess, now: _now());
  }

  AiDraft _failed(String model) => AiDraft.failed(modelName: model, message: notRecognizedMessage, createdAt: _now());

  // ---- ML Kit's labels ----

  /// Labels about the room rather than the item.
  static const Set<String> _sceneLabels = {
    'room', 'wall', 'floor', 'flooring', 'ceiling', 'interior design', 'building', 'house', 'sky', 'selfie',
  };

  /// The labels from every photo, each once at its best confidence, most likely first.
  static List<SeenLabel> usefulLabels(List<Sighting> sightings) => MlKitItemDetector.mergeLabels([
        for (final s in sightings) ...s.labels,
      ]).where((l) => !_sceneLabels.contains(l.text.toLowerCase())).take(maxLabels).toList();

  /// Words in ML Kit's labels that point to a category. More specific first.
  static const Map<ItemCategory, List<String>> categoryWords = {
    ItemCategory.mattress: ['mattress'],
    ItemCategory.bed: ['bed', 'bunk bed', 'bed frame', 'headboard'],
    ItemCategory.desk: ['desk'],
    ItemCategory.sofa: ['couch', 'sofa', 'futon', 'loveseat'],
    ItemCategory.chair: ['chair', 'armchair', 'stool', 'office chair'],
    ItemCategory.dresser: ['dresser', 'drawer', 'chest of drawers', 'cabinet', 'cabinetry', 'wardrobe'],
    ItemCategory.shelving: ['shelf', 'shelves', 'shelving', 'bookcase', 'bookshelf'],
    ItemCategory.table: ['table', 'coffee table', 'nightstand'],
    ItemCategory.airConditioner: ['air conditioner', 'air conditioning'],
    ItemCategory.fan: ['fan', 'ceiling fan'],
    ItemCategory.lighting: ['lamp', 'lampshade', 'chandelier', 'light fixture', 'lighting'],
    ItemCategory.appliance: [
      'refrigerator', 'fridge', 'microwave', 'oven', 'toaster', 'kettle', 'television', 'monitor', 'vacuum',
      'washing machine', 'heater', 'blender', 'coffee maker', 'appliance',
    ],
    ItemCategory.kitchenware: ['cup', 'mug', 'plate', 'bowl', 'pan', 'cookware', 'tableware', 'cutlery', 'dishware'],
    ItemCategory.decor: [
      'vase', 'mirror', 'rug', 'carpet', 'curtain', 'painting', 'picture frame', 'poster', 'clock', 'cushion',
      'pillow', 'houseplant', 'flowerpot', 'candle',
    ],
  };

  /// The most likely label that names a category, or null if none does.
  static ({ItemCategory category, SeenLabel label})? guessCategory(List<SeenLabel> labels) {
    for (final label in labels) {
      final text = label.text.toLowerCase();
      for (final entry in categoryWords.entries) {
        if (entry.value.any((w) => RegExp('\\b${RegExp.escape(w)}\\b').hasMatch(text))) {
          return (category: entry.key, label: label);
        }
      }
    }
    return null;
  }

  /// A draft from ML Kit alone: the label as the title, its category, and no
  /// description. Failed if nothing looks like a furniture or household item.
  static AiDraft labelDraft(
    List<SeenLabel> labels,
    ({ItemCategory category, SeenLabel label})? guess, {
    required DateTime now,
  }) {
    if (guess == null) {
      return AiDraft.failed(modelName: labelsModelName, message: notRecognizedMessage, createdAt: now);
    }
    final title = guess.label.text.trim();
    return AiDraft(
      modelName: labelsModelName,
      createdAt: now,
      fields: [
        AiField(
          name: AiDraft.titleField,
          suggestedValue: _clip(title[0].toUpperCase() + title.substring(1), Item.maxTitleLength),
          confidence: guess.label.confidence,
        ),
        AiField(name: AiDraft.categoryField, suggestedValue: guess.category.name, confidence: guess.label.confidence),
        AiField(name: AiDraft.descriptionField, suggestedValue: '', confidence: 0),
      ],
    );
  }

  // ---- Gemma ----

  /// The instructions sent to Gemma, with ML Kit's [labels] listed in them.
  static String prompt(List<SeenLabel> labels) => '''
You help a university student list a used furniture or household item for the next tenant of their apartment.
A camera app looked at photos of one item and saw these things, most likely first:
${[for (final l in labels) '- ${l.text} (${l.confidence.toStringAsFixed(2)})'].join('\n')}

Return JSON with:
- recognized: false if nothing in the list is a furniture or household item, otherwise true.
- title: a short, plain name for the item, at most 6 words, for example "Wooden desk" or "Window AC unit". Name the item, not the room.
- category: the closest of: ${[for (final c in ItemCategory.values) c.name].join(', ')}.
- description: one short sentence about the item, using only what the list says. Do not guess color, brand, size, or condition.
Use simple English that non-native speakers understand. Never mention a price.''';

  /// The JSON shape Gemma's reply must follow: recognized, title, category, and description.
  static final Map<String, Object?> schema = {
    'type': 'object',
    'properties': {
      'recognized': {'type': 'boolean'},
      'title': {'type': 'string', 'maxLength': Item.maxTitleLength},
      'category': {
        'type': 'string',
        'enum': [for (final c in ItemCategory.values) c.name],
      },
      'description': {'type': 'string', 'maxLength': 200},
    },
    'required': ['recognized', 'title', 'category', 'description'],
    'additionalProperties': false,
  };

  /// Turns Gemma's JSON into a draft. Null means the reply is unusable and the
  /// labels should be used instead. Gemma's own sense of confidence isn't
  /// reliable, so confidence comes from ML Kit: a title or category ML Kit's
  /// labels back up gets that label's confidence; anything else is "Not sure".
  static AiDraft? parseReply(
    String? reply, {
    required List<SeenLabel> labels,
    required ({ItemCategory category, SeenLabel label})? guess,
    required String modelName,
    required DateTime now,
  }) {
    final decoded = _decode(reply);
    if (decoded == null) return null;
    if (decoded['recognized'] != true) {
      // Trust ML Kit if it clearly saw a household item; otherwise agree with Gemma.
      return guess == null
          ? AiDraft.failed(modelName: modelName, message: notRecognizedMessage, createdAt: now)
          : null;
    }
    final title = _clip((decoded['title'] as String? ?? '').trim(), Item.maxTitleLength);
    if (title.isEmpty) return null;
    final category = ItemCategory.fromName(decoded['category'] as String?);
    final description = _clip((decoded['description'] as String? ?? '').trim(), Item.maxDescriptionLength);

    final lowerTitle = title.toLowerCase();
    final titleLabel = labels.where((l) => lowerTitle.contains(l.text.toLowerCase())).firstOrNull;
    final backed = category != null && category == guess?.category;

    return AiDraft(
      modelName: modelName,
      createdAt: now,
      fields: [
        AiField(
          name: AiDraft.titleField,
          suggestedValue: title,
          confidence: titleLabel?.confidence ?? unbackedConfidence,
        ),
        AiField(
          name: AiDraft.categoryField,
          suggestedValue: (category ?? ItemCategory.other).name,
          confidence: category == null ? 0 : (backed ? guess!.label.confidence : unbackedConfidence),
        ),
        AiField(
          name: AiDraft.descriptionField,
          suggestedValue: description,
          confidence: description.isEmpty ? 0 : descriptionConfidence,
        ),
      ],
    );
  }

  /// The JSON object in [reply], allowing for text or code fences around it.
  static Map<String, dynamic>? _decode(String? reply) {
    if (reply == null) return null;
    final start = reply.indexOf('{');
    final end = reply.lastIndexOf('}');
    if (start < 0 || end <= start) return null;
    try {
      final decoded = jsonDecode(reply.substring(start, end + 1));
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  static String _clip(String value, int max) => value.length <= max ? value : value.substring(0, max).trimRight();
}
