import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../data/seed_data.dart';
import '../models/food_item.dart';
import '../models/restaurant.dart';
import '../models/voucher.dart';

/// Live catalog (restaurants + menu items) from Firestore.
///
/// Until the database is seeded (or if it cannot be reached) the bundled
/// starter catalog is shown so the app is never empty.
class CatalogStore extends ChangeNotifier {
  CatalogStore._();
  static final CatalogStore instance = CatalogStore._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _restaurantsCol => _db.collection('restaurants');
  CollectionReference<Map<String, dynamic>> get _itemsCol => _db.collection('items');
  CollectionReference<Map<String, dynamic>> get _vouchersCol => _db.collection('vouchers');

  StreamSubscription? _rSub;
  // ignore: unused_field
  StreamSubscription? _iSub;

  List<Restaurant> _restaurants = const [];
  List<FoodItem> _items = const [];
  bool _restaurantsLoaded = false, _itemsLoaded = false;
  bool _remoteRestaurants = false, _remoteItems = false;
  String? _error;

  bool get loaded => _restaurantsLoaded && _itemsLoaded;

  /// True while showing the bundled starter catalog instead of Firestore data.
  bool get usingSeed => !_remoteRestaurants || !_remoteItems;
  String? get error => _error;

  /// Active restaurants (admins see all via [allRestaurants]).
  List<Restaurant> get restaurants => _restaurants.where((r) => r.active).toList();
  List<Restaurant> get allRestaurants => _restaurants;

  /// Items customers can order: available and from an active restaurant.
  List<FoodItem> get items {
    final activeIds = restaurants.map((r) => r.id).toSet();
    return _items.where((i) => i.available && activeIds.contains(i.restaurantId)).toList();
  }

  List<FoodItem> get allItems => _items;

  Map<String, Restaurant> get restaurantMap => {for (final r in _restaurants) r.id: r};

  Restaurant? restaurantById(String id) {
    for (final r in _restaurants) {
      if (r.id == id) return r;
    }
    return null;
  }

  FoodItem? itemById(String id) {
    for (final i in _items) {
      if (i.id == id) return i;
    }
    return null;
  }

  List<FoodItem> itemsFor(String restaurantId) =>
      items.where((i) => i.restaurantId == restaurantId).toList();

  /// Every area served (restaurant locations + delivery areas), sorted.
  List<String> get areas {
    final s = <String>{};
    for (final r in restaurants) {
      if (r.area.isNotEmpty) s.add(r.area);
      s.addAll(r.deliveryAreas);
    }
    return s.toList()..sort();
  }

  List<String> get cuisines {
    final s = <String>{};
    for (final r in restaurants) {
      s.addAll(r.cuisines);
    }
    return s.toList()..sort();
  }

  void start() {
    if (_rSub != null) return;
    _restaurants = seedRestaurants;
    _items = seedItems;
    _rSub = _restaurantsCol.orderBy('sortOrder').snapshots().listen((snap) {
      _restaurantsLoaded = true;
      _error = null;
      if (snap.docs.isEmpty) {
        _remoteRestaurants = false;
        _restaurants = seedRestaurants;
      } else {
        _remoteRestaurants = true;
        _restaurants = snap.docs.map((d) => Restaurant.fromMap(d.id, d.data())).toList();
      }
      notifyListeners();
    }, onError: _onError);
    _iSub = _itemsCol.snapshots().listen((snap) {
      _itemsLoaded = true;
      if (snap.docs.isEmpty) {
        _remoteItems = false;
        _items = seedItems;
      } else {
        _remoteItems = true;
        _items = snap.docs.map((d) => FoodItem.fromMap(d.id, d.data())).toList()
          ..sort((a, b) => a.restaurantId == b.restaurantId
              ? a.price.compareTo(b.price)
              : a.restaurantId.compareTo(b.restaurantId));
      }
      notifyListeners();
    }, onError: _onError);
  }

  void _onError(Object e) {
    debugPrint('Catalog stream error: $e');
    _error = e.toString();
    _restaurantsLoaded = true;
    _itemsLoaded = true;
    notifyListeners();
  }

  // ---------------- Admin operations ----------------

  Future<void> saveRestaurant(Restaurant r, {bool isNew = false}) async {
    final doc = isNew ? _restaurantsCol.doc() : _restaurantsCol.doc(r.id);
    await doc.set(r.toMap());
  }

  /// Deletes a restaurant and all of its menu items.
  Future<void> deleteRestaurant(String id) async {
    final items = await _itemsCol.where('restaurantId', isEqualTo: id).get();
    final batch = _db.batch();
    for (final d in items.docs) {
      batch.delete(d.reference);
    }
    batch.delete(_restaurantsCol.doc(id));
    await batch.commit();
  }

  Future<void> saveItem(FoodItem item, {bool isNew = false}) async {
    final doc = isNew ? _itemsCol.doc() : _itemsCol.doc(item.id);
    await doc.set(item.toMap());
  }

  Future<void> deleteItem(String id) => _itemsCol.doc(id).delete();

  /// Writes the bundled starter catalog + vouchers to Firestore.
  /// Existing documents with the same id are overwritten; others are kept.
  Future<void> seedDatabase() async {
    final batch = _db.batch();
    for (final r in seedRestaurants) {
      batch.set(_restaurantsCol.doc(r.id), r.toMap());
    }
    for (final i in seedItems) {
      batch.set(_itemsCol.doc(i.id), {...i.toMap(), 'createdAt': FieldValue.serverTimestamp()});
    }
    for (final v in seedVouchers) {
      batch.set(_vouchersCol.doc(v.code), v.toMap());
    }
    await batch.commit();
  }
}

/// Vouchers (`vouchers/{CODE}`).
class VoucherService {
  VoucherService._();
  static final VoucherService instance = VoucherService._();

  final CollectionReference<Map<String, dynamic>> _col = FirebaseFirestore.instance.collection('vouchers');

  Stream<List<Voucher>> watchAll() => _col.snapshots().map(
        (s) => s.docs.map((d) => Voucher.fromMap(d.id, d.data())).toList()
          ..sort((a, b) => a.code.compareTo(b.code)),
      );

  Stream<List<Voucher>> watchUsable() =>
      watchAll().map((l) => l.where((v) => v.isUsable).toList());

  /// Looks a code up (case-insensitive). Returns null when it doesn't exist.
  Future<Voucher?> find(String code) async {
    final c = code.trim().toUpperCase();
    if (c.isEmpty) return null;
    final d = await _col.doc(c).get();
    if (!d.exists) return null;
    return Voucher.fromMap(d.id, d.data()!);
  }

  Future<void> save(Voucher v) => _col.doc(v.code.toUpperCase()).set(v.toMap());
  Future<void> delete(String code) => _col.doc(code).delete();
}
