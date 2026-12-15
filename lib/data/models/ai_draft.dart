// Model: AiDraft, AiField. Drafted title, category, description with 'Not sure' confidence (FR-9).

/// One field the vision model filled in. It stays highlighted until the seller
/// confirms it ("Looks right") or edits it (FR-9, US-3).
class AiField {
  /// Creates a field the model filled in.
  AiField({
    required this.name,
    required this.suggestedValue,
    required this.confidence,
    this.finalValue,
    this.confirmed = false,
  });

  /// Below this confidence the field shows a "Not sure" badge.
  static const double unsureThreshold = 0.7;

  /// Which field this is: [AiDraft.titleField], [AiDraft.categoryField], or [AiDraft.descriptionField].
  final String name;
  /// The value the model suggested.
  final String suggestedValue;

  /// What the seller kept or typed. Null until they act on the field.
  String? finalValue;

  /// From 0 to 1, as reported by the model.
  final double confidence;
  /// True once the seller confirmed or edited the field.
  bool confirmed;

  /// Whether to show the "Not sure" badge.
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

  /// The seller's value if they acted on the field, otherwise the suggestion.
  String value() => finalValue ?? suggestedValue;

  /// The map stored for this field inside the item's AI draft.
  Map<String, dynamic> toMap() => {
        'name': name,
        'suggestedValue': suggestedValue,
        'finalValue': finalValue,
        'confidence': confidence,
        'confirmed': confirmed,
      };

  /// Reads a field stored inside an AI draft.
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
  /// Creates a draft with the fields the model filled in.
  AiDraft({
    required this.modelName,
    required this.fields,
    required this.createdAt,
    this.recognitionFailed = false,
    this.errorMessage,
  });

  /// A draft for photos the model couldn't recognize. [message] is shown to the seller.
  factory AiDraft.failed({required String modelName, required String message, required DateTime createdAt}) =>
      AiDraft(modelName: modelName, fields: [], createdAt: createdAt, recognitionFailed: true, errorMessage: message);

  /// The name of the title field.
  static const String titleField = 'title';
  /// The name of the category field.
  static const String categoryField = 'category';
  /// The name of the description field.
  static const String descriptionField = 'description';

  /// The model that wrote the draft.
  final String modelName;
  /// The fields the model filled in. Empty when [recognitionFailed].
  final List<AiField> fields;
  /// True when the model couldn't recognize the item.
  final bool recognitionFailed;

  /// Why recognition failed, as a short sentence for the seller.
  final String? errorMessage;
  /// When the draft was made.
  final DateTime createdAt;

  /// The field called [name], or null if the model didn't fill it in.
  AiField? field(String name) {
    for (final f in fields) {
      if (f.name == name) return f;
    }
    return null;
  }

  /// How many fields the seller still has to confirm or edit.
  int unconfirmedCount() => fields.where((f) => !f.confirmed).length;

  /// Whether the seller checked every field.
  bool allConfirmed() => unconfirmedCount() == 0;

  /// The map stored for this draft inside its item.
  Map<String, dynamic> toMap() => {
        'modelName': modelName,
        'fields': [for (final f in fields) f.toMap()],
        'recognitionFailed': recognitionFailed,
        'errorMessage': errorMessage,
        'createdAt': createdAt,
      };

  /// Reads a draft stored inside an item.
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
