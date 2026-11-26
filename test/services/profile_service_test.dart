import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/core/errors/app_exception.dart';
import 'package:handoff/data/models/browse_sort.dart';
import 'package:handoff/data/models/user.dart';
import 'package:handoff/services/profile_service.dart';
import 'package:mockito/mockito.dart';

import '../helpers.dart';
import '../mocks.dart';

void main() {
  late MockUserRepository users;
  late ProfileService service;

  setUp(() {
    users = MockUserRepository();
    service = ProfileService(users: users);
  });

  test('completeProfile saves name, phone, and push choice', () async {
    when(users.getById('u1')).thenAnswer((_) async => testUser(name: '', profileComplete: false));

    final user = await service.completeProfile(userId: 'u1', name: 'Arjun R.', phone: '6175550142', pushEnabled: false);

    final saved = verify(users.update(captureAny)).captured.single as User;
    expect(saved.name, 'Arjun R.');
    expect(saved.phone, '6175550142');
    expect(saved.notificationPrefs.pushEnabled, isFalse);
    expect(saved.profileComplete, isTrue);
    expect(user, same(saved));
  });

  test('rejects a blank name or bad phone without saving', () async {
    await expectLater(
      service.completeProfile(userId: 'u1', name: ' ', pushEnabled: true),
      throwsA(isA<AppException>().having((e) => e.kind, 'kind', AppErrorKind.validation)),
    );
    await expectLater(
      service.updateProfile(userId: 'u1', name: 'Arjun', phone: '123'),
      throwsA(isA<AppException>()),
    );
    verifyNever(users.update(any));
  });

  test('updateProfile keeps profileComplete and clears a blank phone', () async {
    when(users.getById('u1')).thenAnswer((_) async => testUser(phone: '6175550142'));

    await service.updateProfile(userId: 'u1', name: 'Arjun Rao', phone: '');

    final saved = verify(users.update(captureAny)).captured.single as User;
    expect(saved.name, 'Arjun Rao');
    expect(saved.phone, isNull);
    expect(saved.profileComplete, isTrue);
  });

  test('updateAlertSettings saves the new preferences', () async {
    when(users.getById('u1')).thenAnswer((_) async => testUser());
    const prefs = NotificationPreferences(messages: false, reminders: false);

    await service.updateAlertSettings('u1', prefs);

    final saved = verify(users.update(captureAny)).captured.single as User;
    expect(saved.notificationPrefs, prefs);
  });

  test('saveBrowseSort remembers or clears the sort (FR-17)', () async {
    when(users.getById('u1')).thenAnswer((_) async => testUser());
    const newest = BrowseSort(BrowseSortField.dateListed, SortOrder.descending);

    await service.saveBrowseSort('u1', newest);
    expect((verify(users.update(captureAny)).captured.single as User).savedBrowseSort, newest);

    await service.saveBrowseSort('u1', null);
    expect((verify(users.update(captureAny)).captured.single as User).savedBrowseSort, isNull);
  });

  test('throws notFound when the user document is missing', () async {
    when(users.getById('u1')).thenAnswer((_) async => null);
    await expectLater(
      service.updateAlertSettings('u1', const NotificationPreferences()),
      throwsA(isA<AppException>().having((e) => e.kind, 'kind', AppErrorKind.notFound)),
    );
  });
}
