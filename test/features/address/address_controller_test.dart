import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/core/errors/app_exception.dart';
import 'package:handoff/data/models/address.dart';
import 'package:handoff/data/models/handoff.dart';
import 'package:handoff/data/models/unit.dart';
import 'package:handoff/features/address/controllers/address_controller.dart';
import 'package:mockito/mockito.dart';

import '../../helpers.dart';
import '../../mocks.dart';

const prediction = AddressPrediction(placeId: 'p1', mainText: '242 Mission Hill Ave', secondaryText: 'Boston, MA');

Future<void> settle() => Future<void>.delayed(Duration.zero);

JoinResult joinResult(HandoffRole role, DateTime moveDate) {
  final address = Address.fromSuggestion(testSuggestion(), testNow);
  final unit = Unit.create(address.id, '2', testNow);
  return JoinResult(
    address: address,
    unit: unit,
    handoff: Handoff(
      id: 'h1',
      userId: 'u1',
      addressId: address.id,
      unitId: unit.id,
      role: role,
      moveDate: moveDate,
      createdAt: testNow,
    ),
    addressCreated: false,
    unitCreated: false,
    unitsAtAddress: [UnitSummary(unitId: unit.id, displayLabel: 'Unit 2', availableItemCount: 5, isOwnUnit: true)],
  );
}

void main() {
  late MockAddressService service;
  late AddressController form;

  setUp(() {
    service = MockAddressService();
    form = AddressController(service, role: HandoffRole.movingOut, clock: () => testNow, debounce: Duration.zero);
  });

  tearDown(() => form.dispose());

  test('savedAs previews the normalized unit', () {
    form.setUnit('Apt #2');
    expect(form.savedAs, 'Saved as Unit 2');
    form.setUnit('Apt');
    expect(form.savedAs, isNull);
  });

  test('move-out uses the picked Boston time; move-in uses noon Boston', () {
    form
      ..setMoveDay(DateTime(2026, 8, 31))
      ..setMoveTime(18, 0);
    expect(form.moveDateUtc, DateTime.utc(2026, 8, 31, 22));

    form.changeRole();
    expect(form.role, HandoffRole.movingIn);
    expect(form.moveDateUtc, DateTime.utc(2026, 8, 31, 16));
  });

  test('move-out time defaults to 12:00 PM', () {
    form.setMoveDay(DateTime(2026, 8, 31));
    expect(form.moveDateUtc, DateTime.utc(2026, 8, 31, 16));
  });

  test('search waits for 3 characters, then shows predictions', () async {
    when(service.autocomplete(any)).thenAnswer((_) async => [prediction]);

    form.search('24');
    await settle();
    verifyNever(service.autocomplete(any));

    form.search('242 Mis');
    await settle();
    await settle();
    expect(form.predictions, [prediction]);
    expect(form.searching, isFalse);
  });

  test('a slow, older search does not overwrite a newer one', () async {
    when(service.autocomplete('242 Mis')).thenAnswer((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      return [const AddressPrediction(placeId: 'old', mainText: 'Old')];
    });
    when(service.autocomplete('75 Pet')).thenAnswer((_) async => [prediction]);

    form.search('242 Mis');
    await settle();
    form.search('75 Pet');
    await Future<void>.delayed(const Duration(milliseconds: 40));

    expect(form.predictions, [prediction]);
  });

  test('can submit only with an address, a valid unit, and a date', () async {
    when(service.resolve(prediction)).thenAnswer((_) async => testSuggestion());
    expect(form.canSubmit, isFalse);

    await form.selectPrediction(prediction);
    form.setUnit('2');
    expect(form.canSubmit, isFalse);

    form.setMoveDay(DateTime(2026, 8, 31));
    expect(form.canSubmit, isTrue);
  });

  test('submit joins with the computed move time and keeps the result', () async {
    when(service.resolve(prediction)).thenAnswer((_) async => testSuggestion());
    when(service.join(
      userId: anyNamed('userId'),
      suggestion: anyNamed('suggestion'),
      rawUnit: anyNamed('rawUnit'),
      role: anyNamed('role'),
      moveDate: anyNamed('moveDate'),
    )).thenAnswer((inv) async => joinResult(HandoffRole.movingOut, inv.namedArguments[#moveDate] as DateTime));

    await form.selectPrediction(prediction);
    form
      ..setUnit('Apt #2')
      ..setMoveDay(DateTime(2026, 8, 31))
      ..setMoveTime(18, 0);

    expect(await form.submit('u1'), isTrue);

    verify(service.join(
      userId: 'u1',
      suggestion: anyNamed('suggestion'),
      rawUnit: 'Apt #2',
      role: HandoffRole.movingOut,
      moveDate: DateTime.utc(2026, 8, 31, 22),
    )).called(1);
    expect(form.result, isNotNull);
    expect(form.canSubmit, isFalse);

    form.changeRole();
    expect(form.role, HandoffRole.movingOut, reason: 'role is locked after joining');
  });

  test('a failed join shows the error and allows another try', () async {
    when(service.resolve(prediction)).thenAnswer((_) async => testSuggestion());
    when(service.join(
      userId: anyNamed('userId'),
      suggestion: anyNamed('suggestion'),
      rawUnit: anyNamed('rawUnit'),
      role: anyNamed('role'),
      moveDate: anyNamed('moveDate'),
    )).thenThrow(const AppException('No connection.', kind: AppErrorKind.network));

    await form.selectPrediction(prediction);
    form
      ..setUnit('2')
      ..setMoveDay(DateTime(2026, 8, 31));

    expect(await form.submit('u1'), isFalse);
    expect(form.error?.message, 'No connection.');
    expect(form.busy, isFalse);
    expect(form.canSubmit, isTrue);
  });
}
