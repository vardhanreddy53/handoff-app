import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_ai/firebase_ai.dart';

import '../core/errors/app_exception.dart';
import '../data/models/ai_draft.dart';
import '../data/models/item.dart';

/// Image recognition through Firebase AI Logic (FR-9, NFR-2). An off-the-shelf
/// model, with no custom training.
abstract interface class VisionService {
  String get modelName;

  /// Drafts a title, category, and description from photos of one item.
  /// Returns a failed draft if the item isn't recognized; throws an
  /// [AppException] if the model can't be reached.
  Future<AiDraft> recognizeItem(List<Uint8List> jpegPhotos);
}

/// Gemini through Firebase AI Logic. The model name can be changed without a
/// code change: `flutter run --dart-define=VISION_MODEL=...`.
///
/// Uses the Vertex AI backend (`agentPlatform`), which bills to the project's
/// Google Cloud billing account, so Cloud credits and the budget alert cover it.
/// The Gemini Developer API backend (`googleAI`) needs separately prepaid
/// AI Studio credit on Blaze projects.
class GeminiVisionService implements VisionService {
  GeminiVisionService({required this.modelName, GenerativeModel? model, DateTime Function()? clock})
      : _model = model ?? _createModel(modelName),
        _now = clock ?? (() => DateTime.now().toUtc());

  static const String defaultModel = 'gemini-3.1-flash-lite';

  /// Drafts must appear within 5 seconds (NFR-1); give the network some slack before giving up.
  static const Duration timeout = Duration(seconds: 15);

  @override
  final String modelName;
  final GenerativeModel _model;
  final DateTime Function() _now;

  static const String prompt = '''
You help a university student list a used furniture or household item for the next tenant of their apartment.
All photos show the same item. Return:
- title: a short, plain name of at most 6 words, for example "Full-size bed frame" or "Window AC unit".
- category: the closest category from the list.
- description: one or two short sentences about what you can see: material, color, size, and any visible wear.
Use simple English that non-native speakers understand. Never mention or suggest a price.
For each field, give your confidence from 0 to 1.
If the photos don't clearly show a furniture or household item, set recognized to false.''';

  static final Schema responseSchema = Schema.object(
    properties: {
      'recognized': Schema.boolean(),
      'title': Schema.string(),
      'category': Schema.enumString(enumValues: [for (final c in ItemCategory.values) c.name]),
      'description': Schema.string(),
      'titleConfidence': Schema.number(minimum: 0, maximum: 1),
      'categoryConfidence': Schema.number(minimum: 0, maximum: 1),
      'descriptionConfidence': Schema.number(minimum: 0, maximum: 1),
    },
  );

  static GenerativeModel _createModel(String modelName) => FirebaseAI.agentPlatform().generativeModel(
        model: modelName,
        generationConfig: GenerationConfig(
          responseMimeType: 'application/json',
          responseSchema: responseSchema,
          temperature: 0.2,
        ),
      );

  @override
  Future<AiDraft> recognizeItem(List<Uint8List> jpegPhotos) async {
    try {
      final response = await _model.generateContent([
        Content.multi([TextPart(prompt), for (final photo in jpegPhotos) InlineDataPart('image/jpeg', photo)]),
      ]).timeout(timeout);
      return parseDraft(response.text, modelName: modelName, now: _now());
    } on TimeoutException catch (e) {
      throw AppException('Recognition took too long. Check your connection and try again.',
          kind: AppErrorKind.network, cause: e);
    } on FirebaseAIException catch (e) {
      throw AppException("We couldn't reach the item recognizer. Try again in a moment.",
          kind: AppErrorKind.network, cause: e);
    }
  }

  static const String notRecognizedMessage = "We couldn't tell what this item is.";

  /// Turns the model's JSON into an [AiDraft]. Anything unexpected becomes a
  /// failed draft, so the seller can still fill the fields in by hand.
  static AiDraft parseDraft(String? json, {required String modelName, required DateTime now}) {
    AiDraft failed() => AiDraft.failed(modelName: modelName, message: notRecognizedMessage, createdAt: now);
    if (json == null || json.trim().isEmpty) return failed();

    final Object? decoded;
    try {
      decoded = jsonDecode(json);
    } on FormatException {
      return failed();
    }
    if (decoded is! Map<String, dynamic> || decoded['recognized'] != true) return failed();

    final title = _clip((decoded['title'] as String? ?? '').trim(), Item.maxTitleLength);
    if (title.isEmpty) return failed();
    final category = ItemCategory.fromName(decoded['category'] as String?);
    final description = _clip((decoded['description'] as String? ?? '').trim(), Item.maxDescriptionLength);

    double confidence(String key) => ((decoded as Map<String, dynamic>)[key] as num? ?? 0).toDouble().clamp(0, 1);

    return AiDraft(
      modelName: modelName,
      createdAt: now,
      fields: [
        AiField(name: AiDraft.titleField, suggestedValue: title, confidence: confidence('titleConfidence')),
        AiField(
          name: AiDraft.categoryField,
          suggestedValue: (category ?? ItemCategory.other).name,
          // A category outside the list is always worth a second look.
          confidence: category == null ? 0 : confidence('categoryConfidence'),
        ),
        AiField(
          name: AiDraft.descriptionField,
          suggestedValue: description,
          confidence: description.isEmpty ? 0 : confidence('descriptionConfidence'),
        ),
      ],
    );
  }

  static String _clip(String value, int max) => value.length <= max ? value : value.substring(0, max).trimRight();
}
