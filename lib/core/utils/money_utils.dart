import 'package:intl/intl.dart';

/// Prices are stored as whole cents (an `int`) so sums never drift. These
/// helpers turn cents into labels and what the seller types into cents.
abstract final class MoneyUtils {
  /// Highest price a seller can set: $10,000.
  static const int maxPriceCents = 1000000;

  static final NumberFormat _whole = NumberFormat.currency(locale: 'en_US', symbol: r'$', decimalDigits: 0);
  static final NumberFormat _cents = NumberFormat.currency(locale: 'en_US', symbol: r'$', decimalDigits: 2);

  /// "$40", "$1,200", or "$12.50". Whole dollars drop the ".00".
  static String format(int cents) => cents % 100 == 0 ? _whole.format(cents ~/ 100) : _cents.format(cents / 100);

  /// "Free" for free items, otherwise the price. Empty when no price is set yet.
  static String priceLabel(int? cents, {required bool isFree}) {
    if (isFree) return 'Free';
    return cents == null ? '' : format(cents);
  }

  /// The price as the seller would type it: "40" or "12.50". Empty for null.
  static String toInput(int? cents) {
    if (cents == null) return '';
    final dollars = cents ~/ 100;
    final rest = cents % 100;
    return rest == 0 ? '$dollars' : '$dollars.${rest.toString().padLeft(2, '0')}';
  }

  static final RegExp _amount = RegExp(r'^(\d{1,7})(?:\.(\d{1,2}))?$');

  /// Reads what the seller typed: "40", "$40", "12.5", "1,200". Returns cents,
  /// or null if it isn't a price from $0 to [maxPriceCents].
  static int? parseDollars(String input) {
    final cleaned = input.replaceAll(RegExp(r'[\s,$]'), '');
    final match = _amount.firstMatch(cleaned);
    if (match == null) return null;
    final dollars = int.parse(match.group(1)!);
    final cents = dollars * 100 + int.parse((match.group(2) ?? '').padRight(2, '0'));
    return cents > maxPriceCents ? null : cents;
  }
}
