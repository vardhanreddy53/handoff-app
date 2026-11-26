import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/core/errors/app_exception.dart';
import 'package:handoff/data/repositories/places_gateway.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Map<String, dynamic> details({bool withNumber = true}) => {
      'formattedAddress': '242 Mission Hill Ave, Boston, MA 02120, USA',
      'location': {'latitude': 42.3307, 'longitude': -71.1058},
      'addressComponents': [
        if (withNumber) {'longText': '242', 'shortText': '242', 'types': ['street_number']},
        {'longText': 'Mission Hill Avenue', 'shortText': 'Mission Hill Ave', 'types': ['route']},
        {'longText': 'Boston', 'shortText': 'Boston', 'types': ['locality', 'political']},
        {'longText': 'Massachusetts', 'shortText': 'MA', 'types': ['administrative_area_level_1']},
        {'longText': '02120', 'shortText': '02120', 'types': ['postal_code']},
      ],
    };

void main() {
  group('GooglePlacesGateway', () {
    test('autocomplete sends the key and session, and reads predictions', () async {
      late http.Request sent;
      final gateway = GooglePlacesGateway(
        apiKey: 'test-key',
        client: MockClient((request) async {
          sent = request;
          return http.Response(
            jsonEncode({
              'suggestions': [
                {
                  'placePrediction': {
                    'placeId': 'abc',
                    'text': {'text': '242 Mission Hill Ave, Boston, MA, USA'},
                    'structuredFormat': {
                      'mainText': {'text': '242 Mission Hill Ave'},
                      'secondaryText': {'text': 'Boston, MA, USA'},
                    },
                  },
                },
                {'queryPrediction': {}},
              ],
            }),
            200,
          );
        }),
      );

      final results = await gateway.autocomplete('242 Mission', 'session-1');

      expect(sent.headers['X-Goog-Api-Key'], 'test-key');
      expect((jsonDecode(sent.body) as Map)['sessionToken'], 'session-1');
      expect(results, hasLength(1));
      expect(results.single.placeId, 'abc');
      expect(results.single.mainText, '242 Mission Hill Ave');
      expect(results.single.fullText, '242 Mission Hill Ave, Boston, MA, USA');
    });

    test('parseDetails builds a street, city, state, ZIP, and position', () {
      final address = GooglePlacesGateway.parseDetails('abc', details());
      expect(address.street, '242 Mission Hill Ave');
      expect(address.displayAddress, '242 Mission Hill Ave, Boston, MA 02120');
      expect([address.city, address.state, address.zip], ['Boston', 'MA', '02120']);
      expect([address.latitude, address.longitude], [42.3307, -71.1058]);
    });

    test('parseDetails rejects an address without a building number', () {
      expect(
        () => GooglePlacesGateway.parseDetails('abc', details(withNumber: false)),
        throwsA(isA<AppException>().having((e) => e.kind, 'kind', AppErrorKind.validation)),
      );
    });

    test('a server error becomes a plain AppException', () async {
      final gateway = GooglePlacesGateway(
        apiKey: 'k',
        client: MockClient((_) async => http.Response('denied', 403)),
      );
      await expectLater(gateway.details('abc', 's'), throwsA(isA<AppException>()));
    });

    test('a network failure is retryable', () async {
      final gateway = GooglePlacesGateway(
        apiKey: 'k',
        client: MockClient((_) async => throw http.ClientException('offline')),
      );
      await expectLater(
        gateway.autocomplete('242 Mission', 's'),
        throwsA(isA<AppException>().having((e) => e.canRetry, 'canRetry', isTrue)),
      );
    });
  });

  test('DemoPlacesGateway matches and resolves sample addresses', () async {
    const gateway = DemoPlacesGateway();
    final results = await gateway.autocomplete('mission', 's');
    expect(results.single.mainText, '242 Mission Hill Ave');
    final address = await gateway.details(results.single.placeId, 's');
    expect(address.zip, '02120');
  });
}
