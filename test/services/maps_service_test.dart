import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/core/errors/app_exception.dart';
import 'package:handoff/data/models/address.dart';
import 'package:handoff/services/maps_service.dart';
import 'package:mockito/mockito.dart';

import '../helpers.dart';
import '../mocks.dart';

/// 242 Mission Hill Ave, about a mile from campus.
Address missionHill() => Address(
      id: 'addr',
      normalizedKey: 'addr',
      displayAddress: '242 Mission Hill Ave, Boston, MA 02120',
      street: '242 Mission Hill Ave',
      city: 'Boston',
      state: 'MA',
      zip: '02120',
      latitude: 42.3307,
      longitude: -71.1061,
      createdAt: testNow,
    );

void main() {
  group('distance to campus (FR-40)', () {
    test('is zero at the campus and about 69 miles one degree of latitude north', () {
      expect(MapsService.distanceToCampusMiles(MapsService.campusLatitude, MapsService.campusLongitude), 0);
      expect(
        MapsService.distanceToCampusMiles(MapsService.campusLatitude + 1, MapsService.campusLongitude),
        closeTo(69.1, 0.1),
      );
    });

    test('Mission Hill is about a mile away', () {
      expect(MapsService.distanceToCampusMiles(42.3307, -71.1061), closeTo(1.07, 0.05));
    });

    test('reads as plain words (NFR-7)', () {
      expect(MapsService.distanceLabel(0.04), "Less than 0.1 miles from Northeastern's Boston campus");
      expect(MapsService.distanceLabel(0.64), "0.6 miles from Northeastern's Boston campus");
      expect(MapsService.distanceLabel(1.04), "1 mile from Northeastern's Boston campus");
      expect(MapsService.distanceLabel(1.26), "1.3 miles from Northeastern's Boston campus");
      expect(MapsService.distanceLabel(12.4), "12 miles from Northeastern's Boston campus");
    });
  });

  group('directions', () {
    test("open Apple Maps on an iPhone and Google Maps elsewhere, from where the phone is", () {
      final repo = MockAddressRepository();
      final iphone = MapsService(addresses: repo, platform: TargetPlatform.iOS).directionsUri(missionHill());
      expect(iphone.host, 'maps.apple.com');
      expect(iphone.queryParameters['daddr'], '42.3307,-71.1061');

      final android = MapsService(addresses: repo, platform: TargetPlatform.android).directionsUri(missionHill());
      expect(android.toString(), 'https://www.google.com/maps/dir/?api=1&destination=42.3307%2C-71.1061');
    });

    test("hand the link to the phone, and say so when it can't open", () async {
      final opened = <Uri>[];
      var works = true;
      final maps = MapsService(
        addresses: MockAddressRepository(),
        platform: TargetPlatform.iOS,
        launcher: (uri) async {
          opened.add(uri);
          return works;
        },
      );

      await maps.openDirections(missionHill());
      expect(opened.single.host, 'maps.apple.com');

      works = false;
      await expectLater(maps.openDirections(missionHill()), throwsA(isA<AppException>()));
    });
  });

  test('loads the building from its address id', () async {
    final repo = MockAddressRepository();
    when(repo.getById('addr')).thenAnswer((_) async => missionHill());
    expect((await MapsService(addresses: repo).address('addr'))?.street, '242 Mission Hill Ave');
  });
}
