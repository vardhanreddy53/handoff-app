import 'package:handoff/data/models/address.dart';
import 'package:handoff/data/models/user.dart';

final DateTime testNow = DateTime.utc(2026, 8, 20, 14);

User testUser({
  String id = 'u1',
  String email = 'arjun.r@northeastern.edu',
  String name = 'Arjun R.',
  bool profileComplete = true,
  String? phone,
}) {
  return User(
    id: id,
    email: email,
    name: name,
    emailVerified: true,
    profileComplete: profileComplete,
    phone: phone,
    createdAt: testNow,
    lastActiveAt: testNow,
  );
}

AddressSuggestion testSuggestion({
  String street = '242 Mission Hill Ave',
  String zip = '02120',
  String city = 'Boston',
}) {
  return AddressSuggestion(
    placeId: 'p1',
    displayAddress: '$street, $city, MA $zip',
    street: street,
    city: city,
    state: 'MA',
    zip: zip,
    latitude: 42.33,
    longitude: -71.1,
  );
}
