import 'package:cloud_firestore/cloud_firestore.dart';

import '../app/config.dart';

class Voucher {
  final String code;
  final String description;
  final double percent;
  final double maxDiscount;
  final double minOrder;
  final bool active;
  final DateTime? expiresAt;

  const Voucher({
    required this.code,
    required this.percent,
    this.description = '',
    this.maxDiscount = 0,
    this.minOrder = 0,
    this.active = true,
    this.expiresAt,
  });

  bool get isExpired => expiresAt != null && DateTime.now().isAfter(expiresAt!);
  bool get isUsable => active && !isExpired;

  /// Returns null when the voucher applies, or a user-facing reason otherwise.
  String? whyNotApplicable(double subtotal) {
    if (!active) return 'This voucher is no longer active.';
    if (isExpired) return 'This voucher has expired.';
    if (subtotal < minOrder) return 'Minimum order for ${code.toUpperCase()} is ${formatMoney(minOrder)}.';
    return null;
  }

  /// Discount for a given subtotal (0 when not applicable).
  double discountFor(double subtotal) {
    if (whyNotApplicable(subtotal) != null) return 0;
    var d = subtotal * percent / 100;
    if (maxDiscount > 0 && d > maxDiscount) d = maxDiscount;
    if (d > subtotal) d = subtotal;
    return round2(d);
  }

  String get headline {
    final cap = maxDiscount > 0 ? ' (up to ${formatMoney(maxDiscount)})' : '';
    return '${percent.toStringAsFixed(percent % 1 == 0 ? 0 : 1)}% off$cap';
  }

  factory Voucher.fromMap(String id, Map<String, dynamic> m) => Voucher(
        code: (m['code'] ?? id) as String,
        description: (m['description'] ?? '') as String,
        percent: ((m['percent'] ?? 0) as num).toDouble(),
        maxDiscount: ((m['maxDiscount'] ?? 0) as num).toDouble(),
        minOrder: ((m['minOrder'] ?? 0) as num).toDouble(),
        active: (m['active'] ?? true) as bool,
        expiresAt: m['expiresAt'] is Timestamp ? (m['expiresAt'] as Timestamp).toDate() : null,
      );

  Map<String, dynamic> toMap() => {
        'code': code,
        'description': description,
        'percent': percent,
        'maxDiscount': maxDiscount,
        'minOrder': minOrder,
        'active': active,
        'expiresAt': expiresAt == null ? null : Timestamp.fromDate(expiresAt!),
      };
}
