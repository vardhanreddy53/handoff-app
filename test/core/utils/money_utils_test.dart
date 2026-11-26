import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/core/utils/money_utils.dart';

void main() {
  test('format drops .00 for whole dollars and groups thousands', () {
    expect(MoneyUtils.format(4000), r'$40');
    expect(MoneyUtils.format(1250), r'$12.50');
    expect(MoneyUtils.format(120000), r'$1,200');
    expect(MoneyUtils.format(0), r'$0');
  });

  test('priceLabel says Free for free items and is empty without a price', () {
    expect(MoneyUtils.priceLabel(0, isFree: true), 'Free');
    expect(MoneyUtils.priceLabel(null, isFree: false), '');
    expect(MoneyUtils.priceLabel(1500, isFree: false), r'$15');
  });

  test('toInput is what the seller would type', () {
    expect(MoneyUtils.toInput(4000), '40');
    expect(MoneyUtils.toInput(1205), '12.05');
    expect(MoneyUtils.toInput(null), '');
  });

  group('parseDollars', () {
    const valid = {'40': 4000, r'$40': 4000, '12.5': 1250, '12.50': 1250, '1,200': 120000, ' 0 ': 0, '10000': 1000000};
    valid.forEach((input, cents) {
      test('"$input" -> $cents', () => expect(MoneyUtils.parseDollars(input), cents));
    });

    for (final input in ['', 'abc', '12.345', '-5', '10000.01', '4 0 . 0 0 0']) {
      test('"$input" is not a price', () => expect(MoneyUtils.parseDollars(input), isNull));
    }
  });
}
