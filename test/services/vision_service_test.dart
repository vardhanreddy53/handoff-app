import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/data/models/ai_draft.dart';
import 'package:handoff/data/models/item.dart';
import 'package:handoff/services/vision_service.dart';

import '../helpers.dart';

AiDraft parse(Object? json) => GeminiVisionService.parseDraft(
      json is String ? json : jsonEncode(json),
      modelName: 'm',
      now: testNow,
    );

void main() {
  test('reads title, category, and description with confidences (FR-9)', () {
    final draft = parse({
      'recognized': true,
      'title': 'Window AC unit',
      'category': 'airConditioner',
      'description': 'White window unit. Cools a bedroom.',
      'titleConfidence': 0.95,
      'categoryConfidence': 0.6,
      'descriptionConfidence': 1.4,
    });

    expect(draft.recognitionFailed, isFalse);
    expect(draft.field(AiDraft.titleField)!.suggestedValue, 'Window AC unit');
    expect(draft.field(AiDraft.categoryField)!.suggestedValue, 'airConditioner');
    expect(draft.field(AiDraft.categoryField)!.isUnsure(), isTrue);
    expect(draft.field(AiDraft.descriptionField)!.confidence, 1, reason: 'clamped to 0..1');
    expect(draft.unconfirmedCount(), 3);
    expect(draft.fields.map((f) => f.name), isNot(contains('price')), reason: 'never a price (FR-10)');
  });

  test('an unknown category becomes Other and is marked unsure', () {
    final draft = parse({'recognized': true, 'title': 'Lava lamp', 'category': 'lamp', 'titleConfidence': 0.9});
    final category = draft.field(AiDraft.categoryField)!;
    expect(category.suggestedValue, ItemCategory.other.name);
    expect(category.isUnsure(), isTrue);
    expect(draft.field(AiDraft.descriptionField)!.isUnsure(), isTrue, reason: 'empty description');
  });

  test('a long title is shortened to the limit', () {
    final draft = parse({'recognized': true, 'title': 'A' * 80, 'category': 'desk'});
    expect(draft.field(AiDraft.titleField)!.suggestedValue, hasLength(Item.maxTitleLength));
  });

  for (final entry in {
    'not recognized': {'recognized': false, 'title': 'Cat'},
    'no title': {'recognized': true, 'title': '  '},
    'not JSON': 'Sorry, I cannot help with that.',
    'a list': [1, 2],
    'empty': '',
  }.entries) {
    test('${entry.key} becomes a failed draft', () {
      final draft = parse(entry.value);
      expect(draft.recognitionFailed, isTrue);
      expect(draft.errorMessage, GeminiVisionService.notRecognizedMessage);
      expect(draft.fields, isEmpty);
    });
  }

  test('null text becomes a failed draft', () {
    expect(GeminiVisionService.parseDraft(null, modelName: 'm', now: testNow).recognitionFailed, isTrue);
  });
}
