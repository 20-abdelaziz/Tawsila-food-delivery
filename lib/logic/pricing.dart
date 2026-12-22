import '../app/config.dart';
import '../models/restaurant.dart';
import '../models/voucher.dart';

/// Minimal line input for price calculations (keeps this logic pure/testable).
class PriceLine {
  final double unitPrice;
  final int quantity;
  final String restaurantId;
  const PriceLine({required this.unitPrice, required this.quantity, required this.restaurantId});
}

class PriceBreakdown {
  final double subtotal;
  final double deliveryFee;
  final double serviceFee;
  final double discount;
  final String? voucherError;

  const PriceBreakdown({
    required this.subtotal,
    required this.deliveryFee,
    required this.serviceFee,
    required this.discount,
    this.voucherError,
  });

  double get total => round2(subtotal + deliveryFee + serviceFee - discount);

  static const empty = PriceBreakdown(subtotal: 0, deliveryFee: 0, serviceFee: 0, discount: 0);
}

/// Computes an order's totals.
///
/// * subtotal = Σ unit price × quantity
/// * delivery fee = sum of each distinct restaurant's fee (delivery only)
/// * service fee = flat [AppConfig.serviceFee] for non-empty orders
/// * discount = voucher % of subtotal, capped by the voucher's max discount
PriceBreakdown computePrice({
  required List<PriceLine> lines,
  required Map<String, Restaurant> restaurants,
  required String mode,
  Voucher? voucher,
  double serviceFee = AppConfig.serviceFee,
}) {
  if (lines.isEmpty) return PriceBreakdown.empty;
  final subtotal = round2(lines.fold<double>(0, (s, l) => s + l.unitPrice * l.quantity));
  double delivery = 0;
  if (mode == ServiceMode.delivery) {
    for (final rid in lines.map((l) => l.restaurantId).toSet()) {
      delivery += restaurants[rid]?.deliveryFee ?? 0;
    }
  }
  final discount = voucher?.discountFor(subtotal) ?? 0;
  return PriceBreakdown(
    subtotal: subtotal,
    deliveryFee: round2(delivery),
    serviceFee: serviceFee,
    discount: discount,
    voucherError: voucher?.whyNotApplicable(subtotal),
  );
}

/// Estimated minutes until the order is ready / delivered.
int estimateEtaMinutes({
  required Iterable<int> prepMinutes,
  required Iterable<Restaurant> restaurants,
  required String mode,
}) {
  final prep = prepMinutes.isEmpty ? 15 : prepMinutes.reduce((a, b) => a > b ? a : b);
  if (mode != ServiceMode.delivery) return prep + 5;
  final travel = restaurants.isEmpty
      ? 25
      : restaurants.map((r) => r.deliveryMinutes).reduce((a, b) => a > b ? a : b);
  // deliveryMinutes already includes typical prep; never promise less than prep + 10.
  return travel < prep + 10 ? prep + 10 : travel;
}
