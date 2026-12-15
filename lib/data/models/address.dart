// Model: Address, AddressSuggestion, AddressPrediction (FR-5, FR-40).

/// One row in the autocomplete list, before the full address is looked up.
class AddressPrediction {
  /// Creates one autocomplete row.
  const AddressPrediction({required this.placeId, required this.mainText, this.secondaryText = ''});

  /// The Google Places id, used to look up the full address.
  final String placeId;

  /// "242 Mission Hill Ave"
  final String mainText;

  /// "Boston, MA, USA"
  final String secondaryText;

  /// The main and secondary text on one line.
  String get fullText => secondaryText.isEmpty ? mainText : '$mainText, $secondaryText';
}

/// A full address picked from autocomplete, with its map position (FR-5, FR-40).
class AddressSuggestion {
  /// Creates a full address from a Google Places lookup.
  const AddressSuggestion({
    required this.placeId,
    required this.displayAddress,
    required this.street,
    required this.city,
    required this.state,
    required this.zip,
    required this.latitude,
    required this.longitude,
  });

  /// The Google Places id this address came from.
  final String placeId;

  /// "242 Mission Hill Ave, Boston, MA 02120"
  final String displayAddress;

  /// "242 Mission Hill Ave"
  final String street;
  /// The city, for example "Boston".
  final String city;
  /// The state, for example "MA".
  final String state;
  /// The ZIP code, for example "02120".
  final String zip;
  /// The building's latitude, for the map.
  final double latitude;
  /// The building's longitude, for the map.
  final double longitude;
}

/// An apartment building, saved once in a standard format so everyone at the
/// same address ends up in the same place (FR-5). Stored in `addresses/{normalizedKey}`.
class Address {
  /// Creates a building record.
  Address({
    required this.id,
    required this.normalizedKey,
    required this.displayAddress,
    required this.street,
    required this.city,
    required this.state,
    required this.zip,
    required this.latitude,
    required this.longitude,
    required this.createdAt,
    this.timeZone = 'America/New_York',
  });

  /// A new building from an autocomplete pick. Its id comes from [normalize].
  factory Address.fromSuggestion(AddressSuggestion suggestion, DateTime now) {
    final key = normalize(suggestion);
    return Address(
      id: key,
      normalizedKey: key,
      displayAddress: suggestion.displayAddress,
      street: suggestion.street,
      city: suggestion.city,
      state: suggestion.state,
      zip: suggestion.zip,
      latitude: suggestion.latitude,
      longitude: suggestion.longitude,
      createdAt: now,
    );
  }

  /// The document id. Always equal to [normalizedKey], so two people adding the
  /// same building at once still end up with one Address.
  final String id;
  /// The canonical key from [normalize], for example `242-mission-hill-ave-02120`.
  final String normalizedKey;
  /// The full address people see, for example "242 Mission Hill Ave, Boston, MA 02120".
  final String displayAddress;
  /// The street line, for example "242 Mission Hill Ave".
  final String street;
  /// The city the building is in.
  final String city;
  /// The state the building is in.
  final String state;
  /// The building's ZIP code.
  final String zip;
  /// The building's latitude, for the map.
  final double latitude;
  /// The building's longitude, for the map.
  final double longitude;
  /// The building's time zone name. Boston time (`America/New_York`) by default.
  final String timeZone;
  /// When the first person added this building, in UTC.
  final DateTime createdAt;

  static const Map<String, String> _abbreviations = {
    'avenue': 'ave',
    'street': 'st',
    'road': 'rd',
    'boulevard': 'blvd',
    'drive': 'dr',
    'place': 'pl',
    'terrace': 'ter',
    'court': 'ct',
    'lane': 'ln',
    'square': 'sq',
    'parkway': 'pkwy',
    'highway': 'hwy',
    'circle': 'cir',
    'north': 'n',
    'south': 's',
    'east': 'e',
    'west': 'w',
  };

  /// The canonical key for a building: street and ZIP code, lower case, with
  /// common words shortened, so "242 Mission Hill Avenue" and "242 Mission Hill Ave"
  /// match (FR-5). Example: `242-mission-hill-ave-02120`.
  static String normalize(AddressSuggestion suggestion) {
    final words = suggestion.street
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .map((w) => _abbreviations[w] ?? w);
    final zip = RegExp(r'\d{5}').stringMatch(suggestion.zip);
    final area = zip ?? suggestion.city.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');
    return [...words, area].join('-');
  }

  /// The Firestore fields for this building.
  Map<String, dynamic> toMap() => {
        'normalizedKey': normalizedKey,
        'displayAddress': displayAddress,
        'street': street,
        'city': city,
        'state': state,
        'zip': zip,
        'latitude': latitude,
        'longitude': longitude,
        'timeZone': timeZone,
        'createdAt': createdAt,
      };

  /// Reads a building stored under [id].
  factory Address.fromMap(String id, Map<String, dynamic> map) => Address(
        id: id,
        normalizedKey: map['normalizedKey'] as String? ?? id,
        displayAddress: map['displayAddress'] as String? ?? '',
        street: map['street'] as String? ?? '',
        city: map['city'] as String? ?? '',
        state: map['state'] as String? ?? '',
        zip: map['zip'] as String? ?? '',
        latitude: (map['latitude'] as num?)?.toDouble() ?? 0,
        longitude: (map['longitude'] as num?)?.toDouble() ?? 0,
        timeZone: map['timeZone'] as String? ?? 'America/New_York',
        createdAt: map['createdAt'] as DateTime? ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      );
}
