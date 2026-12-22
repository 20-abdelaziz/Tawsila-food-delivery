import 'package:flutter/foundation.dart';

import '../logic/pricing.dart';
import '../models/food_item.dart';
import '../models/restaurant.dart';
import '../models/voucher.dart';
import 'catalog_store.dart';

class CartLine {
  final FoodItem item;
  int quantity;
  String note;
  CartLine(this.item, this.quantity, {this.note = ''});
  double get lineTotal => item.price * quantity;
}

/// In-memory shopping cart for the current session.
class CartStore extends ChangeNotifier {
  CartStore._();
  static final CartStore instance = CartStore._();

  static const int maxQuantity = 50;

  final Map<String, CartLine> _lines = {};
  String mode = ServiceMode.delivery;
  Voucher? voucher;

  List<CartLine> get lines => _lines.values.toList();
  bool get isEmpty => _lines.isEmpty;
  int get count => _lines.values.fold(0, (s, l) => s + l.quantity);
  int quantityOf(String itemId) => _lines[itemId]?.quantity ?? 0;

  Set<String> get restaurantIds => _lines.values.map((l) => l.item.restaurantId).toSet();

  List<Restaurant> get restaurants => restaurantIds
      .map(CatalogStore.instance.restaurantById)
      .whereType<Restaurant>()
      .toList();

  /// Service modes every restaurant in the cart supports.
  List<String> get availableModes {
    final rs = restaurants;
    if (rs.isEmpty) return ServiceMode.all;
    return ServiceMode.all.where((m) => rs.every((r) => r.offers(m))).toList();
  }

  PriceBreakdown get price => computePrice(
        lines: _lines.values
            .map((l) => PriceLine(unitPrice: l.item.price, quantity: l.quantity, restaurantId: l.item.restaurantId))
            .toList(),
        restaurants: CatalogStore.instance.restaurantMap,
        mode: mode,
        voucher: voucher,
      );

  void add(FoodItem item, {int quantity = 1, String note = ''}) {
    final existing = _lines[item.id];
    if (existing != null) {
      existing.quantity = (existing.quantity + quantity).clamp(1, maxQuantity);
      if (note.isNotEmpty) existing.note = note;
    } else {
      _lines[item.id] = CartLine(item, quantity.clamp(1, maxQuantity), note: note);
    }
    _ensureValidMode();
    notifyListeners();
  }

  void setQuantity(String itemId, int quantity) {
    final l = _lines[itemId];
    if (l == null) return;
    if (quantity <= 0) {
      _lines.remove(itemId);
    } else {
      l.quantity = quantity.clamp(1, maxQuantity);
    }
    _ensureValidMode();
    notifyListeners();
  }

  void remove(String itemId) => setQuantity(itemId, 0);

  void setMode(String m) {
    mode = m;
    notifyListeners();
  }

  void applyVoucher(Voucher? v) {
    voucher = v;
    notifyListeners();
  }

  void clear() {
    _lines.clear();
    voucher = null;
    notifyListeners();
  }

  void _ensureValidMode() {
    final modes = availableModes;
    if (modes.isNotEmpty && !modes.contains(mode)) mode = modes.first;
  }
}
