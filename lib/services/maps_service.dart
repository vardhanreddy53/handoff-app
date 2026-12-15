import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/errors/app_exception.dart';
import '../data/models/address.dart';
import '../data/repositories/address_repository.dart';

/// The map view on Browse (FR-40, US-4): where the building is, how far it is
/// from Northeastern's Boston campus, and directions in the phone's maps app.
/// The number of items in each unit comes from Browse's live list
/// ([BrowseController.unitCounts]), so nothing extra is read.
class MapsService {
  /// Creates the service with the address repository.
  ///
  /// [launcher] and the platform can be replaced in tests.
  MapsService({
    required this._addresses,
    Future<bool> Function(Uri uri)? launcher,
    this._platform,
  }) : _launch = launcher ?? ((uri) => launchUrl(uri, mode: LaunchMode.externalApplication));

  final AddressRepository _addresses;
  final Future<bool> Function(Uri uri) _launch;
  final TargetPlatform? _platform;

  /// Centennial Common, the middle of Northeastern's Boston campus.
  static const double campusLatitude = 42.3398;
  /// The campus point's longitude. See [campusLatitude].
  static const double campusLongitude = -71.0892;

  static const double _earthRadiusMiles = 3958.8;

  /// The building, with its coordinates. Null if it can't be found.
  Future<Address?> address(String addressId) => _addresses.getById(addressId);

  /// Straight-line distance from [latitude], [longitude] to the campus, in miles.
  static double distanceToCampusMiles(double latitude, double longitude) {
    double radians(double degrees) => degrees * math.pi / 180;
    final dLat = radians(campusLatitude - latitude);
    final dLng = radians(campusLongitude - longitude);
    final a = math.pow(math.sin(dLat / 2), 2) +
        math.cos(radians(latitude)) * math.cos(radians(campusLatitude)) * math.pow(math.sin(dLng / 2), 2);
    return 2 * _earthRadiusMiles * math.asin(math.sqrt(a));
  }

  /// "0.6 miles from Northeastern's Boston campus", in plain words (NFR-7).
  static String distanceLabel(double miles) {
    final String amount;
    if (miles < 0.1) {
      return "Less than 0.1 miles from Northeastern's Boston campus";
    } else if (miles < 10) {
      final rounded = (miles * 10).round() / 10;
      amount = rounded == 1 ? '1 mile' : '${rounded.toStringAsFixed(1)} miles';
    } else {
      amount = '${miles.round()} miles';
    }
    return "$amount from Northeastern's Boston campus";
  }

  /// Directions to the building in the phone's own maps app: Apple Maps on an
  /// iPhone, Google Maps elsewhere. Starts from where the phone is.
  Uri directionsUri(Address address) {
    final destination = '${address.latitude},${address.longitude}';
    if ((_platform ?? defaultTargetPlatform) == TargetPlatform.iOS) {
      return Uri.https('maps.apple.com', '/', {'daddr': destination, 'q': address.displayAddress});
    }
    return Uri.https('www.google.com', '/maps/dir/', {'api': '1', 'destination': destination});
  }

  /// Opens [directionsUri] for [address] in the phone's maps app.
  ///
  /// Throws [AppException] if no maps app opens.
  Future<void> openDirections(Address address) async {
    var opened = false;
    try {
      opened = await _launch(directionsUri(address));
    } catch (_) {
      opened = false;
    }
    if (!opened) {
      throw const AppException("We couldn't open your maps app.", kind: AppErrorKind.unknown);
    }
  }
}
