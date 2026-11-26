// Model: BalancePayment, PaymentMethod, PaymentStatus, SellerBalance. Mark paid with a recorded method, seller confirms (FR-28).

/// How a buyer paid. Only recorded: these never open Venmo or Zelle, and
/// Handoff never holds or moves money (FR-21, FR-22, FR-29).
enum PaymentMethod {
  venmo('Venmo'),
  zelle('Zelle'),
  cash('Cash');

  const PaymentMethod(this.label);

  final String label;

  static PaymentMethod? fromName(String? name) {
    for (final m in values) {
      if (m.name == name) return m;
    }
    return null;
  }
}
