import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/data/models/user.dart';

import '../../helpers.dart';

void main() {
  group('User', () {
    test('round-trips through a map', () {
      final user = testUser(phone: '+1 617 555 0142')
        ..notificationPrefs = const NotificationPreferences(messages: false)
        ..addDeviceToken('device-1');

      final copy = User.fromMap(user.id, user.toMap());

      expect(copy.id, user.id);
      expect(copy.email, user.email);
      expect(copy.name, user.name);
      expect(copy.phone, '+1 617 555 0142');
      expect(copy.profileComplete, isTrue);
      expect(copy.notificationPrefs, const NotificationPreferences(messages: false));
      expect(copy.deviceTokens, ['device-1']);
      expect(copy.createdAt, user.createdAt);
    });

    test('fromMap fills in defaults for missing fields', () {
      final user = User.fromMap('u1', {'email': 'a@northeastern.edu'});
      expect(user.name, '');
      expect(user.profileComplete, isFalse);
      expect(user.notificationPrefs, const NotificationPreferences());
      expect(user.deviceTokens, isEmpty);
    });

    test('completeProfile sets name, phone, push alerts, and marks the profile done', () {
      final user = testUser(name: '', profileComplete: false);
      user.completeProfile('  Arjun R. ', null, ' 6175550142 ', false);

      expect(user.name, 'Arjun R.');
      expect(user.phone, '6175550142');
      expect(user.notificationPrefs.pushEnabled, isFalse);
      expect(user.profileComplete, isTrue);
    });

    test('updateProfile treats a blank phone as no phone', () {
      final user = testUser(phone: '6175550142');
      user.updateProfile('Arjun', null, '   ');
      expect(user.phone, isNull);
    });

    test('device tokens are not duplicated', () {
      final user = testUser()
        ..addDeviceToken('a')
        ..addDeviceToken('a')
        ..addDeviceToken('b')
        ..removeDeviceToken('a');
      expect(user.deviceTokens, ['b']);
    });

    test('public profile shows only name, photo, and verified', () {
      final map = testUser(phone: '6175550142').toPublicProfile().toMap();
      expect(map.keys, unorderedEquals(['name', 'photoUrl', 'verified']));
    });

    test('firstName is the first word of the name', () {
      expect(testUser(name: 'Arjun R.').firstName, 'Arjun');
    });
  });
}
