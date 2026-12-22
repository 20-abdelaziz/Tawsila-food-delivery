import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/order.dart';

/// Orders (`orders/{id}`).
class OrderService {
  OrderService._();
  static final OrderService instance = OrderService._();

  final CollectionReference<Map<String, dynamic>> _col = FirebaseFirestore.instance.collection('orders');

  Future<String> place(FoodOrder order) async {
    final ref = await _col.add(order.toCreateMap());
    return ref.id;
  }

  Stream<FoodOrder?> watch(String id) =>
      _col.doc(id).snapshots().map((d) => d.exists ? FoodOrder.fromMap(d.id, d.data()!) : null);

  /// A user's orders, newest first (sorted client-side so no composite index is needed).
  Stream<List<FoodOrder>> watchForUser(String uid) =>
      _col.where('userId', isEqualTo: uid).snapshots().map(_sorted);

  /// All orders (admin only).
  Stream<List<FoodOrder>> watchAll() => _col.orderBy('createdAt', descending: true).snapshots().map(_sorted);

  Future<void> updateStatus(String id, String status) =>
      _col.doc(id).update({'status': status, 'updatedAt': FieldValue.serverTimestamp()});

  Future<void> cancel(String id) => updateStatus(id, OrderStatus.cancelled);

  static List<FoodOrder> _sorted(QuerySnapshot<Map<String, dynamic>> s) =>
      s.docs.map((d) => FoodOrder.fromMap(d.id, d.data())).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
}
