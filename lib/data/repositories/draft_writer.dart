import 'dart:async';

import 'package:flutter_edge_ai/flutter_edge_ai.dart';

/// Writes a listing draft from a prompt with a language model on the phone
/// (FR-9). Wrapped so the vision service can be tested without the model.
abstract interface class DraftWriter {
  /// The model's name, saved with each draft it writes.
  String get modelName;

  /// The model is downloaded and can write right away.
  Future<bool> isReady();

  /// Downloads the model if it isn't on the phone yet. Safe to call again:
  /// a download already running is reused.
  Future<void> prepare();

  /// The download's progress from 0 to 100, or null when nothing is downloading.
  int? get downloadPercent;

  /// Each change to [downloadPercent].
  Stream<int?> get downloadProgress;

  /// The model's reply to [prompt], as JSON matching [schema] when the engine
  /// can enforce it. Throws if the model isn't ready or fails.
  Future<String> write(String prompt, Map<String, Object?> schema);
}

/// Gemma 3 1B (instruction tuned, 4-bit) through LiteRT-LM, on the phone.
///
/// The 584 MB model file is downloaded once per phone from our Firebase
/// Storage (`models/`), where we copied it from Google's Hugging Face repo
/// (litert-community/Gemma3-1B-IT). That repo needs a Hugging Face sign-in,
/// and a token built into the app would be readable by anyone who has it.
/// Gemma is used under the Gemma Terms of Use: https://ai.google.dev/gemma/terms
class GemmaDraftWriter implements DraftWriter {
  /// Creates the writer. `modelUrl` returns the address the model file is downloaded from.
  GemmaDraftWriter({required this._modelUrl});

  /// The model's file name, on the phone and in Firebase Storage.
  static const String modelFile = 'Gemma3-1B-IT_multi-prefill-seq_q4_ekv4096.litertlm';

  /// Where the model file lives in Firebase Storage.
  static const String storagePath = 'models/$modelFile';

  /// Checked after download, so a cut-off file is never loaded.
  static const int modelBytes = 584417280;

  /// The context window: prompt and reply together. 1024 is LiteRT-LM's minimum.
  static const int _contextTokens = 1024;

  /// A title, a category, and two short sentences fit well inside this.
  static const int _replyTokens = 200;

  final Future<String> Function() _modelUrl;
  Future<void>? _preparing;
  final StreamController<int?> _progress = StreamController<int?>.broadcast();
  int? _percent;

  @override
  int? get downloadPercent => _percent;

  @override
  Stream<int?> get downloadProgress => _progress.stream;

  void _report(int? percent) {
    if (percent == _percent) return;
    _percent = percent;
    _progress.add(percent);
  }

  @override
  String get modelName => 'gemma-3-1b-it';

  @override
  Future<bool> isReady() async =>
      FlutterEdgeAi.hasActiveModel() && await FlutterEdgeAi.isModelInstalled(modelFile);

  @override
  Future<void> prepare() => _preparing ??= _install().whenComplete(() => _preparing = null);

  Future<void> _install() async {
    if (await isReady()) return;
    _report(0);
    try {
      await FlutterEdgeAi.installModel(modelType: ModelType.gemmaIt, fileType: ModelFileType.litertlm)
          .fromNetwork(await _modelUrl(), filename: modelFile, expectedSize: modelBytes)
          .withProgress((percent) => _report(percent.clamp(0, 100)))
          .install();
    } finally {
      _report(null);
    }
  }

  @override
  Future<String> write(String prompt, Map<String, Object?> schema) async {
    // The model stays loaded between drafts; getActiveModel returns the same one.
    final model = await FlutterEdgeAi.getActiveModel(
      maxTokens: _contextTokens,
      preferredBackend: PreferredBackend.gpu, // Falls back to the CPU where there's no GPU.
    );
    final format = ResponseFormat.jsonSchema(schema);
    final enforced = model.refusalFor(format) == null;
    final session = await model.openSession(
      temperature: 0.2,
      maxOutputTokens: _replyTokens,
      responseFormat: enforced ? format : null,
    );
    try {
      await session.addQueryChunk(Message(text: prompt, isUser: true));
      return await session.getResponse();
    } on NonConformingStructuredOutputException catch (e) {
      return e.text; // Parsed leniently; a bad reply falls back to ML Kit's labels.
    } on IncompleteStructuredOutputException catch (e) {
      return e.partialText;
    } finally {
      await session.close();
    }
  }
}
