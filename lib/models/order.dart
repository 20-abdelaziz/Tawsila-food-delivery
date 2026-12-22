import 'package:cloud_firestore/cloud_firestore.dart';

class OrderStatus {
  OrderStatus._();
  static const placed = 'placed';
  static const preparing = 'preparing';
  static const ready = 'ready';
  static const onTheWay = 'on_the_way';
  static const delivered = 'delivered';
  static const cancelled = 'cancelled';

  /// The happy-path flow for each service mode.
  static List<String> flowFor(String mode) => mode == 'delivery'
      ? const [placed, preparing, ready, onTheWay, delivered]
      : const [placed, preparing, ready, delivered];

  static String label(String status, {String mode = 'delivery'}) => switch (status) {
        placed => 'Order placed',
        preparing => 'Preparing your food',
        ready => mode == 'delivery'
            ? 'Ready for pickup by rider'
            : mode == 'dine_in'
                ? 'Ready to serve'
                : 'Ready for pickup',
        onTheWay => 'On the way to you',
        delivered => mode == 'delivery' ? 'Delivered' : 'Completed',
        cancelled => 'Cancelled',
        _ => status,
      };

  static bool isActive(String status) => status != delivered && status != cancelled;

  /// Next status an admin can move the order to, or null when final.
  static String? next(String status, String mode) {
    final flow = flowFor(mode);
    final i = flow.indexOf(status);
    if (i < 0 || i == flow.length - 1) return null;
    return flow[i + 1];
  }
}

class OrderLine {
  final String itemId;
  final String name;
  final String imgUrl;
  final double unitPrice;
  final int quantity;
  final String restaurantId;
  final String restaurantName;
  final String note;

  const OrderLine({
    required this.itemId,
    required this.name,
    required this.imgUrl,
    required this.unitPrice,
    required this.quantity,
    required this.restaurantId,
    required this.restaurantName,
    this.note = '',
  });

  double get lineTotal => unitPrice * quantity;

  factory OrderLine.fromMap(Map<String, dynamic> m) => OrderLine(
        itemId: (m['itemId'] ?? '') as String,
        name: (m['name'] ?? '') as String,
        imgUrl: (m['imgUrl'] ?? '') as String,
        unitPrice: ((m['unitPrice'] ?? 0) as num).toDouble(),
        quantity: ((m['quantity'] ?? 1) as num).toInt(),
        restaurantId: (m['restaurantId'] ?? '') as String,
        restaurantName: (m['restaurantName'] ?? '') as String,
        note: (m['note'] ?? '') as String,
      );

  Map<String, dynamic> toMap() => {
        'itemId': itemId,
        'name': name,
        'imgUrl': imgUrl,
        'unitPrice': unitPrice,
        'quantity': quantity,
        'restaurantId': restaurantId,
        'restaurantName': restaurantName,
        'note': note,
      };
}

class FoodOrder {
  final String id;
  final String userId;
  final String userName;
  final String userPhone;
  final List<OrderLine> lines;
  final double subtotal;
  final double deliveryFee;
  final double serviceFee;
  final double discount;
  final double total;
  final String voucherCode;
  final String mode;
  final String address;
  final String paymentMethod;
  final String cardLast4;
  final String status;
  final int etaMinutes;
  final DateTime createdAt;
  final DateTime? updatedAt;

  const FoodOrder({
    required this.id,
    required this.userId,
    required this.userName,
    required this.userPhone,
    required this.lines,
    required this.subtotal,
    required this.deliveryFee,
    required this.serviceFee,
    required this.discount,
    required this.total,
    required this.voucherCode,
    required this.mode,
    required this.address,
    required this.paymentMethod,
    required this.cardLast4,
    required this.status,
    required this.etaMinutes,
    required this.createdAt,
    this.updatedAt,
  });

  int get itemCount => lines.fold(0, (s, l) => s + l.quantity);

  String get restaurantNames => lines.map((l) => l.restaurantName).toSet().join(', ');

  static DateTime _date(dynamic v) {
    if (v is Timestamp) return v.toDate();
    if (v is DateTime) return v;
    return DateTime.now();
  }

  factory FoodOrder.fromMap(String id, Map<String, dynamic> m) => FoodOrder(
        id: id,
        userId: (m['userId'] ?? '') as String,
        userName: (m['userName'] ?? '') as String,
        userPhone: (m['userPhone'] ?? '') as String,
        lines: ((m['lines'] ?? const []) as List)
            .map((e) => OrderLine.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList(),
        subtotal: ((m['subtotal'] ?? 0) as num).toDouble(),
        deliveryFee: ((m['deliveryFee'] ?? 0) as num).toDouble(),
        serviceFee: ((m['serviceFee'] ?? 0) as num).toDouble(),
        discount: ((m['discount'] ?? 0) as num).toDouble(),
        total: ((m['total'] ?? 0) as num).toDouble(),
        voucherCode: (m['voucherCode'] ?? '') as String,
        mode: (m['mode'] ?? 'delivery') as String,
        address: (m['address'] ?? '') as String,
        paymentMethod: (m['paymentMethod'] ?? 'cash') as String,
        cardLast4: (m['cardLast4'] ?? '') as String,
        status: (m['status'] ?? OrderStatus.placed) as String,
        etaMinutes: ((m['etaMinutes'] ?? 30) as num).toInt(),
        createdAt: _date(m['createdAt']),
        updatedAt: m['updatedAt'] == null ? null : _date(m['updatedAt']),
      );

  Map<String, dynamic> toCreateMap() => {
        'userId': userId,
        'userName': userName,
        'userPhone': userPhone,
        'lines': lines.map((l) => l.toMap()).toList(),
        'restaurantIds': lines.map((l) => l.restaurantId).toSet().toList(),
        'subtotal': subtotal,
        'deliveryFee': deliveryFee,
        'serviceFee': serviceFee,
        'discount': discount,
        'total': total,
        'voucherCode': voucherCode,
        'mode': mode,
        'address': address,
        'paymentMethod': paymentMethod,
        'cardLast4': cardLast4,
        'status': OrderStatus.placed,
        'etaMinutes': etaMinutes,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };
}
