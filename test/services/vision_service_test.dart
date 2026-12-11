import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/data/models/ai_draft.dart';
import 'package:handoff/data/models/item.dart';
import 'package:handoff/data/repositories/draft_writer.dart';
import 'package:handoff/data/repositories/item_detector.dart';
import 'package:handoff/services/vision_service.dart';

import '../helpers.dart';

/// Returns one sighting per photo, in order.
class FakeDetector implements ItemDetector {
  FakeDetector(this.sightings);

  final List<Sighting> sightings;
  int calls = 0;

  @override
  Future<Sighting> look(Uint8List jpeg) async => sightings[calls++];
}

class FakeWriter implements DraftWriter {
  FakeWriter({this.ready = true, this.reply = '', this.error, this.hang = false});

  bool ready;
  String reply;
  Object? error;
  bool hang;
  int prepares = 0;
  String? lastPrompt;
  final progress = StreamController<int?>.broadcast();

  @override
  int? downloadPercent;

  @override
  Stream<int?> get downloadProgress => progress.stream;

  @override
  String get modelName => 'gemma-test';

  @override
  Future<bool> isReady() async => ready;

  @override
  Future<void> prepare() async {
    prepares++;
    if (error != null) throw error!;
  }

  @override
  Future<String> write(String prompt, Map<String, Object?> schema) {
    lastPrompt = prompt;
    if (hang) return Completer<String>().future;
    if (error != null) return Future.error(error!);
    return Future.value(reply);
  }
}

Sighting seen(Map<String, double> labels) =>
    Sighting(objectFound: true, labels: [for (final e in labels.entries) SeenLabel(e.key, e.value)]);

String gemma({bool recognized = true, String title = 'Wooden desk', String category = 'desk', String? description}) =>
    jsonEncode({
      'recognized': recognized,
      'title': title,
      'category': category,
      'description': description ?? 'A wooden desk with drawers.',
    });

final photo = Uint8List.fromList([1, 2, 3]);

OnDeviceVisionService service(FakeDetector detector, FakeWriter writer) =>
    OnDeviceVisionService(detector: detector, writer: writer, clock: () => testNow);

String value(AiDraft d, String field) => d.field(field)!.suggestedValue;
double confidence(AiDraft d, String field) => d.field(field)!.confidence;

void main() {
  group('with Gemma ready', () {
    test('drafts from ML Kit labels; confidence comes from the labels (FR-9)', () async {
      final writer = FakeWriter(reply: gemma());
      final draft = await service(FakeDetector([seen({'Desk': 0.92, 'Wood': 0.8, 'Drawer': 0.6})]), writer)
          .recognizeItem([photo]);

      expect(draft.recognitionFailed, isFalse);
      expect(draft.modelName, 'gemma-test');
      expect(value(draft, AiDraft.titleField), 'Wooden desk');
      expect(value(draft, AiDraft.categoryField), 'desk');
      expect(confidence(draft, AiDraft.categoryField), 0.92, reason: 'backed by the Desk label');
      expect(draft.field(AiDraft.titleField)!.isUnsure(), isFalse);
      expect(draft.field(AiDraft.descriptionField)!.isUnsure(), isTrue,
          reason: "Gemma can't see the photo, so the seller checks the description");
      expect(draft.fields.map((f) => f.name), isNot(contains('price')), reason: 'never a price (FR-10)');
      expect(writer.lastPrompt, contains('- Desk (0.92)'));
      expect(writer.lastPrompt, contains('airConditioner'), reason: 'lists every category');
    });

    test('labels from every photo are merged at their best confidence', () async {
      final writer = FakeWriter(reply: gemma());
      await service(
        FakeDetector([
          seen({'Desk': 0.7, 'Room': 0.99}),
          seen({'Desk': 0.9, 'Lamp': 0.55}),
        ]),
        writer,
      ).recognizeItem([photo, photo]);

      expect(writer.lastPrompt, contains('- Desk (0.90)'));
      expect(writer.lastPrompt, isNot(contains('Desk (0.70)')));
      expect(writer.lastPrompt, isNot(contains('Room')), reason: 'labels about the room are dropped');
    });

    test('a category the labels do not back up is marked unsure', () async {
      final draft = await service(
        FakeDetector([seen({'Desk': 0.92})]),
        FakeWriter(reply: gemma(title: 'Side table', category: 'table')),
      ).recognizeItem([photo]);

      expect(value(draft, AiDraft.categoryField), 'table');
      expect(draft.field(AiDraft.categoryField)!.isUnsure(), isTrue);
      expect(draft.field(AiDraft.titleField)!.isUnsure(), isTrue, reason: 'no label in the title');
    });

    test('an unknown category becomes Other and is unsure', () async {
      final draft = await service(FakeDetector([seen({'Desk': 0.9})]), FakeWriter(reply: gemma(category: 'lamp')))
          .recognizeItem([photo]);
      expect(value(draft, AiDraft.categoryField), ItemCategory.other.name);
      expect(confidence(draft, AiDraft.categoryField), 0);
    });

    test('a long title is shortened to the limit', () async {
      final draft = await service(FakeDetector([seen({'Desk': 0.9})]), FakeWriter(reply: gemma(title: 'A' * 80)))
          .recognizeItem([photo]);
      expect(value(draft, AiDraft.titleField), hasLength(Item.maxTitleLength));
    });

    test('JSON with text or code fences around it is still read', () async {
      final draft = await service(
        FakeDetector([seen({'Desk': 0.9})]),
        FakeWriter(reply: '```json\n${gemma()}\n```'),
      ).recognizeItem([photo]);
      expect(value(draft, AiDraft.titleField), 'Wooden desk');
    });

    test('Gemma saying "not recognized" fails only when ML Kit saw nothing household', () async {
      final notHousehold = await service(
        FakeDetector([seen({'Cat': 0.95, 'Whiskers': 0.8})]),
        FakeWriter(reply: gemma(recognized: false)),
      ).recognizeItem([photo]);
      expect(notHousehold.recognitionFailed, isTrue);
      expect(notHousehold.errorMessage, OnDeviceVisionService.notRecognizedMessage);

      final couch = await service(
        FakeDetector([seen({'Couch': 0.88})]),
        FakeWriter(reply: gemma(recognized: false)),
      ).recognizeItem([photo]);
      expect(couch.recognitionFailed, isFalse, reason: 'ML Kit clearly saw a couch');
      expect(value(couch, AiDraft.categoryField), 'sofa');
    });

    for (final entry in {
      'not JSON': 'Sorry, I cannot help with that.',
      'no title': gemma(title: '  '),
      'a list': '[1, 2]',
      'empty': '',
    }.entries) {
      test('${entry.key} from Gemma falls back to the labels', () async {
        final draft = await service(FakeDetector([seen({'Couch': 0.88})]), FakeWriter(reply: entry.value))
            .recognizeItem([photo]);
        expect(draft.modelName, OnDeviceVisionService.labelsModelName);
        expect(value(draft, AiDraft.titleField), 'Couch');
      });
    }

    test('an error from Gemma falls back to the labels', () async {
      final draft = await service(FakeDetector([seen({'Couch': 0.88})]), FakeWriter(error: StateError('GPU')))
          .recognizeItem([photo]);
      expect(draft.modelName, OnDeviceVisionService.labelsModelName);
    });

    test('a slow Gemma falls back to the labels (NFR-1)', () async {
      final draft = await OnDeviceVisionService(
        detector: FakeDetector([seen({'Couch': 0.88})]),
        writer: FakeWriter(hang: true),
        writeTimeout: const Duration(milliseconds: 10),
        clock: () => testNow,
      ).recognizeItem([photo]);
      expect(draft.modelName, OnDeviceVisionService.labelsModelName);
    });
  });

  group('before Gemma is downloaded', () {
    test('drafts a title and category from the labels and starts the download', () async {
      final writer = FakeWriter(ready: false);
      final draft = await service(FakeDetector([seen({'Furniture': 0.95, 'Couch': 0.88})]), writer)
          .recognizeItem([photo]);

      expect(draft.modelName, OnDeviceVisionService.labelsModelName);
      expect(value(draft, AiDraft.titleField), 'Couch', reason: 'the first label that names a category');
      expect(value(draft, AiDraft.categoryField), 'sofa');
      expect(confidence(draft, AiDraft.categoryField), 0.88);
      expect(value(draft, AiDraft.descriptionField), isEmpty);
      expect(draft.field(AiDraft.descriptionField)!.isUnsure(), isTrue);
      expect(writer.lastPrompt, isNull, reason: 'Gemma is not asked');
      expect(writer.prepares, 1);
    });

    test('nothing household in the labels is a failed draft', () async {
      final draft = await service(FakeDetector([seen({'Cat': 0.95})]), FakeWriter(ready: false))
          .recognizeItem([photo]);
      expect(draft.recognitionFailed, isTrue);
    });
  });

  test('no labels at all is a failed draft, without asking Gemma', () async {
    final writer = FakeWriter(reply: gemma());
    final draft = await service(FakeDetector([const Sighting(objectFound: false)]), writer).recognizeItem([photo]);
    expect(draft.recognitionFailed, isTrue);
    expect(writer.lastPrompt, isNull);
  });

  test('passes on how far the model download is', () async {
    final writer = FakeWriter()..downloadPercent = 40;
    final vision = service(FakeDetector([]), writer);
    expect(vision.preparePercent, 40);
    final seen = <int?>[];
    vision.prepareProgress.listen(seen.add);
    writer.progress
      ..add(75)
      ..add(null);
    await pumpEventQueue();
    expect(seen, [75, null]);
  });

  test('prepare never throws', () async {
    final writer = FakeWriter(error: Exception('offline'));
    await service(FakeDetector([]), writer).prepare();
    expect(writer.prepares, 1);
  });

  group('guessCategory', () {
    ItemCategory? guess(String label) => OnDeviceVisionService.guessCategory([SeenLabel(label, 0.9)])?.category;

    test('matches whole words only', () {
      expect(guess('Coffee table'), ItemCategory.table);
      expect(guess('Tablecloth'), isNull);
      expect(guess('Bedroom'), isNull);
      expect(guess('Bed'), ItemCategory.bed);
      expect(guess('Air conditioner'), ItemCategory.airConditioner);
      expect(guess('Couch'), ItemCategory.sofa);
      expect(guess('Bookcase'), ItemCategory.shelving);
    });

    test('a mattress is a mattress, not a bed', () {
      expect(guess('Mattress'), ItemCategory.mattress);
    });
  });

  test('mergeLabels keeps the best confidence of each label, most likely first', () {
    final merged = MlKitItemDetector.mergeLabels(const [
      SeenLabel('Desk', 0.6),
      SeenLabel('Wood', 0.7),
      SeenLabel('desk', 0.9),
    ]);
    expect(merged.map((l) => (l.text, l.confidence)), [('desk', 0.9), ('Wood', 0.7)]);
  });
}
