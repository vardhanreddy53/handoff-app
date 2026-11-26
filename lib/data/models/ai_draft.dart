// Model: AiDraft, AiField. Drafted title, category, description with 'Not sure' confidence (FR-9).

/// One field the vision model filled in. It stays highlighted until the seller
/// confirms it ("Looks right") or edits it (FR-9, US-3).
class AiField {
  AiField({
    required this.name,
    required this.suggestedValue,
    required this.confidence,
    this.finalValue,
    this.confirmed = false,
  });

  /// Below this confidence the field shows a "Not sure" badge.
  static const double unsureThreshold = 0.7;

  final String name;
  final String suggestedValue;

  /// What the seller kept or typed. Null until they act on the field.
  String? finalValue;

  /// From 0 to 1, as reported by the model.
  final double confidence;
  bool confirmed;

  bool isUnsure() => confidence < unsureThreshold;

  /// "Looks right": keep the suggestion.
  void confirm() {
    finalValue ??= suggestedValue;
    confirmed = true;
  }

  /// The seller changed the value. Editing counts as checking the field.
  void edit(String value) {
    finalValue = value;
    confirmed = true;
  }

  String value() => finalValue ?? suggestedValue;

  Map<String, dynamic> toMap() => {
        'name': name,
        'suggestedValue': suggestedValue,
        'finalValue': finalValue,
        'confidence': confidence,
        'confirmed': confirmed,
      };

  factory AiField.fromMap(Map<String, dynamic> data) => AiField(
        name: data['name'] as String? ?? '',
        suggestedValue: data['suggestedValue'] as String? ?? '',
        finalValue: data['finalValue'] as String?,
        confidence: (data['confidence'] as num?)?.toDouble() ?? 0,
        confirmed: data['confirmed'] as bool? ?? false,
      );
}

/// What the vision model drafted from an item's photos (FR-9). If it couldn't
/// recognize the item, [recognitionFailed] is true, there are no fields, and the
/// seller fills everything in by hand. The model never fills in a price (FR-10).
class AiDraft {
  AiDraft({
    required this.modelName,
    required this.fields,
    required this.createdAt,
    this.recognitionFailed = false,
    this.errorMessage,
  });

  factory AiDraft.failed({required String modelName, required String message, required DateTime createdAt}) =>
      AiDraft(modelName: modelName, fields: [], createdAt: createdAt, recognitionFailed: true, errorMessage: message);

  static const String titleField = 'title';
  static const String categoryField = 'category';
  static const String descriptionField = 'description';

  final String modelName;
  final List<AiField> fields;
  final bool recognitionFailed;

  /// Why recognition failed, as a short sentence for the seller.
  final String? errorMessage;
  final DateTime createdAt;

  AiField? field(String name) {
    for (final f in fields) {
      if (f.name == name) return f;
    }
    return null;
  }

  int unconfirmedCount() => fields.where((f) => !f.confirmed).length;

  bool allConfirmed() => unconfirmedCount() == 0;

  Map<String, dynamic> toMap() => {
        'modelName': modelName,
        'fields': [for (final f in fields) f.toMap()],
        'recognitionFailed': recognitionFailed,
        'errorMessage': errorMessage,
        'createdAt': createdAt,
      };

  factory AiDraft.fromMap(Map<String, dynamic> data) => AiDraft(
        modelName: data['modelName'] as String? ?? '',
        fields: [
          for (final f in (data['fields'] as List?) ?? const []) AiField.fromMap(Map<String, dynamic>.from(f as Map)),
        ],
        recognitionFailed: data['recognitionFailed'] as bool? ?? false,
        errorMessage: data['errorMessage'] as String?,
        createdAt: (data['createdAt'] as DateTime?)?.toUtc() ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      );
}
