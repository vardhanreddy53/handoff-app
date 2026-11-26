import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/core/errors/app_exception.dart';
import 'package:handoff/data/models/user.dart';
import 'package:handoff/features/profile/controllers/profile_controller.dart';
import 'package:mockito/mockito.dart';

import '../../helpers.dart';
import '../../mocks.dart';

void main() {
  late MockProfileService service;
  late ProfileController controller;

  setUp(() {
    service = MockProfileService();
    controller = ProfileController(service);
  });

  test('completeProfile passes the form values to the service', () async {
    when(service.completeProfile(
      userId: anyNamed('userId'),
      name: anyNamed('name'),
      phone: anyNamed('phone'),
      pushEnabled: anyNamed('pushEnabled'),
    )).thenAnswer((_) async => testUser());

    final ok = await controller.completeProfile(userId: 'u1', name: 'Arjun R.', phone: '', pushEnabled: true);

    expect(ok, isTrue);
    expect(controller.busy, isFalse);
    verify(service.completeProfile(userId: 'u1', name: 'Arjun R.', phone: '', pushEnabled: true));
  });

  test('shows the service error and can clear it', () async {
    when(service.updateProfile(userId: anyNamed('userId'), name: anyNamed('name'), phone: anyNamed('phone')))
        .thenThrow(const AppException('Enter the name other students will see.', kind: AppErrorKind.validation));

    final ok = await controller.updateProfile(userId: 'u1', name: '');

    expect(ok, isFalse);
    expect(controller.error?.message, 'Enter the name other students will see.');
    controller.clearError();
    expect(controller.error, isNull);
  });

  test('unexpected errors become a plain message', () async {
    when(service.updateAlertSettings(any, any)).thenThrow(StateError('internal'));

    final ok = await controller.updateAlertSettings('u1', const NotificationPreferences());

    expect(ok, isFalse);
    expect(controller.error?.message, AppException.generic.message);
  });
}
