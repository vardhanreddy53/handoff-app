import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/errors/app_exception.dart';
import '../models/address.dart';

/// Address autocomplete (FR-5). Wraps the Google Places API so AddressService
/// can be tested with a mock.
///
/// Every method throws [AppException] with a plain message on failure.
abstract interface class PlacesGateway {
  /// Street addresses matching [query]. Calls that share a [sessionToken] are billed as one search.
  Future<List<AddressPrediction>> autocomplete(String query, String sessionToken);

  /// The full address and map position for a prediction.
  Future<AddressSuggestion> details(String placeId, String sessionToken);
}

/// Google Places API (New). The key comes from `--dart-define=MAPS_API_KEY=...`.
class GooglePlacesGateway implements PlacesGateway {
  /// Creates the gateway with a Maps API key. The HTTP client can be replaced in tests.
  GooglePlacesGateway({required this._apiKey, http.Client? client}) : _client = client ?? http.Client();

  final String _apiKey;
  final http.Client _client;

  static const Duration _timeout = Duration(seconds: 10);

  /// Results lean towards Northeastern's Boston campus.
  static const double _campusLat = 42.3398;
  static const double _campusLng = -71.0892;

  @override
  Future<List<AddressPrediction>> autocomplete(String query, String sessionToken) async {
    final body = await _send(
      () => _client.post(
        Uri.parse('https://places.googleapis.com/v1/places:autocomplete'),
        headers: {'Content-Type': 'application/json', 'X-Goog-Api-Key': _apiKey},
        body: jsonEncode({
          'input': query,
          'sessionToken': sessionToken,
          'includedRegionCodes': ['us'],
          'includedPrimaryTypes': ['street_address', 'premise', 'subpremise'],
          'locationBias': {
            'circle': {
              'center': {'latitude': _campusLat, 'longitude': _campusLng},
              'radius': 30000.0,
            },
          },
        }),
      ),
    );
    final suggestions = body['suggestions'] as List? ?? const [];
    return [
      for (final s in suggestions)
        if (s is Map && s['placePrediction'] is Map) _prediction(s['placePrediction'] as Map),
    ];
  }

  @override
  Future<AddressSuggestion> details(String placeId, String sessionToken) async {
    final body = await _send(
      () => _client.get(
        Uri.parse('https://places.googleapis.com/v1/places/$placeId?sessionToken=$sessionToken'),
        headers: {'X-Goog-Api-Key': _apiKey, 'X-Goog-FieldMask': 'id,formattedAddress,addressComponents,location'},
      ),
    );
    return parseDetails(placeId, body);
  }

  static AddressPrediction _prediction(Map prediction) {
    final format = prediction['structuredFormat'] as Map?;
    final main = (format?['mainText'] as Map?)?['text'] as String?;
    final secondary = (format?['secondaryText'] as Map?)?['text'] as String?;
    final full = (prediction['text'] as Map?)?['text'] as String? ?? '';
    return AddressPrediction(
      placeId: prediction['placeId'] as String? ?? '',
      mainText: main ?? full,
      secondaryText: secondary ?? '',
    );
  }

  /// Turns a Place Details response into an [AddressSuggestion]. Public for tests.
  static AddressSuggestion parseDetails(String placeId, Map<String, dynamic> body) {
    String? part(String type, {bool short = false}) {
      for (final c in body['addressComponents'] as List? ?? const []) {
        if (c is Map && (c['types'] as List? ?? const []).contains(type)) {
          return (short ? c['shortText'] : c['longText']) as String?;
        }
      }
      return null;
    }

    final number = part('street_number');
    final route = part('route', short: true);
    if (number == null || route == null) {
      throw const AppException('Pick a full street address with a building number.', kind: AppErrorKind.validation);
    }
    final city = part('locality') ?? part('postal_town') ?? part('sublocality') ?? '';
    final state = part('administrative_area_level_1', short: true) ?? '';
    final zip = part('postal_code') ?? '';
    final location = body['location'] as Map? ?? const {};
    final street = '$number $route';
    return AddressSuggestion(
      placeId: placeId,
      displayAddress: [street, city, '$state $zip'.trim()].where((p) => p.isNotEmpty).join(', '),
      street: street,
      city: city,
      state: state,
      zip: zip,
      latitude: (location['latitude'] as num?)?.toDouble() ?? 0,
      longitude: (location['longitude'] as num?)?.toDouble() ?? 0,
    );
  }

  Future<Map<String, dynamic>> _send(Future<http.Response> Function() request) async {
    final http.Response response;
    try {
      response = await request().timeout(_timeout);
    } on TimeoutException catch (e) {
      throw AppException('Address search is taking too long. Check your connection.', kind: AppErrorKind.network, cause: e);
    } catch (e) {
      throw AppException("We couldn't search addresses. Check your connection.", kind: AppErrorKind.network, cause: e);
    }
    if (response.statusCode != 200) {
      throw AppException("We couldn't search addresses. Please try again.", cause: response.body);
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }
}

/// A few real Boston addresses, used when no Maps API key is set, so the
/// address flow can be tried in development without one.
class DemoPlacesGateway implements PlacesGateway {
  /// Creates the demo gateway. It needs no API key.
  const DemoPlacesGateway();

  /// The addresses search can find, matched by text.
  static const List<AddressSuggestion> addresses = [
    AddressSuggestion(
      placeId: 'demo-242-mission-hill',
      displayAddress: '242 Mission Hill Ave, Boston, MA 02120',
      street: '242 Mission Hill Ave',
      city: 'Boston',
      state: 'MA',
      zip: '02120',
      latitude: 42.3307,
      longitude: -71.1058,
    ),
    AddressSuggestion(
      placeId: 'demo-75-peterborough',
      displayAddress: '75 Peterborough St, Boston, MA 02215',
      street: '75 Peterborough St',
      city: 'Boston',
      state: 'MA',
      zip: '02215',
      latitude: 42.3436,
      longitude: -71.0992,
    ),
    AddressSuggestion(
      placeId: 'demo-15-parker-hill',
      displayAddress: '15 Parker Hill Ave, Boston, MA 02120',
      street: '15 Parker Hill Ave',
      city: 'Boston',
      state: 'MA',
      zip: '02120',
      latitude: 42.3325,
      longitude: -71.1035,
    ),
  ];

  @override
  Future<List<AddressPrediction>> autocomplete(String query, String sessionToken) async {
    final q = query.trim().toLowerCase();
    return [
      for (final a in addresses)
        if (a.displayAddress.toLowerCase().contains(q))
          AddressPrediction(placeId: a.placeId, mainText: a.street, secondaryText: '${a.city}, ${a.state}'),
    ];
  }

  @override
  Future<AddressSuggestion> details(String placeId, String sessionToken) async =>
      addresses.firstWhere((a) => a.placeId == placeId);
}
