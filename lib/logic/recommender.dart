import '../models/food_item.dart';
import '../models/restaurant.dart';

/// What the customer told the assistant.
class FoodPreferences {
  String? goal; // 'meal' | 'restaurant' | 'surprise'
  Set<String> cuisines = {};
  Set<String> cravings = {}; // chicken, beef, seafood, vegetarian, sweet, light, spicy, drink
  double? budget; // max per item / per person, EGP
  Set<String> restrictions = {}; // vegetarian, vegan, no_gluten, no_dairy, no_nuts, no_egg, no_seafood, no_spicy
  String? mode; // delivery | takeaway | dine_in
  String? area; // null = anywhere

  FoodPreferences();

  FoodPreferences copy() => FoodPreferences()
    ..goal = goal
    ..cuisines = {...cuisines}
    ..cravings = {...cravings}
    ..budget = budget
    ..restrictions = {...restrictions}
    ..mode = mode
    ..area = area;
}

class Restriction {
  Restriction._();
  static const vegetarian = 'vegetarian';
  static const vegan = 'vegan';
  static const noGluten = 'no_gluten';
  static const noDairy = 'no_dairy';
  static const noNuts = 'no_nuts';
  static const noEgg = 'no_egg';
  static const noSeafood = 'no_seafood';
  static const noSpicy = 'no_spicy';

  static const labels = {
    vegetarian: 'Vegetarian',
    vegan: 'Vegan',
    noGluten: 'No gluten',
    noDairy: 'No dairy',
    noNuts: 'Nut allergy',
    noEgg: 'No eggs',
    noSeafood: 'No seafood',
    noSpicy: 'Not spicy',
  };
}

class ItemRecommendation {
  final FoodItem item;
  final Restaurant restaurant;
  final double score;
  final List<String> reasons;
  const ItemRecommendation(this.item, this.restaurant, this.score, this.reasons);
}

class RestaurantRecommendation {
  final Restaurant restaurant;
  final double score;
  final List<String> reasons;
  final List<FoodItem> matchingItems;
  const RestaurantRecommendation(this.restaurant, this.score, this.reasons, this.matchingItems);

  double get fromPrice => matchingItems.isEmpty ? 0 : matchingItems.map((i) => i.price).reduce((a, b) => a < b ? a : b);
}

class RecommendationResult {
  final List<ItemRecommendation> items;
  final List<RestaurantRecommendation> restaurants;
  /// Human-readable list of constraints that were loosened to find matches.
  final List<String> relaxed;
  const RecommendationResult(this.items, this.restaurants, this.relaxed);
  bool get isEmpty => items.isEmpty && restaurants.isEmpty;
}

/// Rule-based recommendation engine over the live catalog.
class Recommender {
  final List<Restaurant> restaurants;
  final List<FoodItem> items;
  Recommender({required this.restaurants, required this.items});

  late final Map<String, Restaurant> _rMap = {for (final r in restaurants) r.id: r};

  bool _restaurantOk(Restaurant r, FoodPreferences p) {
    if (!r.active) return false;
    if (p.mode != null && !r.offers(p.mode!)) return false;
    if (p.area != null) {
      if (p.mode == null || p.mode == 'delivery') {
        if (!r.deliversTo(p.area!)) return false;
      } else if (r.area.toLowerCase() != p.area!.toLowerCase()) {
        return false;
      }
    }
    return true;
  }

  /// Hard dietary constraints — never relaxed.
  bool _dietOk(FoodItem i, FoodPreferences p) {
    final r = p.restrictions;
    if (r.contains(Restriction.vegan) && !i.has(FoodTag.vegan)) return false;
    if (r.contains(Restriction.vegetarian) && !i.has(FoodTag.vegetarian) && !i.has(FoodTag.vegan)) return false;
    if (r.contains(Restriction.noGluten) && i.has(FoodTag.gluten)) return false;
    if (r.contains(Restriction.noDairy) && i.has(FoodTag.dairy)) return false;
    if (r.contains(Restriction.noNuts) && i.has(FoodTag.nuts)) return false;
    if (r.contains(Restriction.noEgg) && i.has(FoodTag.egg)) return false;
    if (r.contains(Restriction.noSeafood) && i.has(FoodTag.seafood)) return false;
    if (r.contains(Restriction.noSpicy) && i.has(FoodTag.spicy)) return false;
    return true;
  }

  bool _cravingMatch(FoodItem i, String c) => switch (c) {
        'light' => i.has(FoodTag.light) || (i.calories > 0 && i.calories <= 500 && !i.has(FoodTag.drink)),
        'vegetarian' => i.has(FoodTag.vegetarian) || i.has(FoodTag.vegan),
        _ => i.has(c),
      };

  RecommendationResult recommend(FoodPreferences prefs, {int limit = 6}) {
    final p = prefs.copy();
    final relaxed = <String>[];

    var result = _run(p, limit);
    if (result.$1.isEmpty && result.$2.isEmpty && p.cravings.isNotEmpty) {
      p.cravings = {};
      relaxed.add('your cravings');
      result = _run(p, limit);
    }
    if (result.$1.isEmpty && result.$2.isEmpty && p.cuisines.isNotEmpty) {
      p.cuisines = {};
      relaxed.add('cuisine');
      result = _run(p, limit);
    }
    if (result.$1.isEmpty && result.$2.isEmpty && p.budget != null) {
      p.budget = p.budget! * 1.5;
      relaxed.add('budget (+50%)');
      result = _run(p, limit);
    }
    if (result.$1.isEmpty && result.$2.isEmpty && p.area != null) {
      p.area = null;
      relaxed.add('location');
      result = _run(p, limit);
    }
    return RecommendationResult(result.$1, result.$2, relaxed);
  }

  (List<ItemRecommendation>, List<RestaurantRecommendation>) _run(FoodPreferences p, int limit) {
    final scored = <ItemRecommendation>[];
    for (final i in items) {
      if (!i.available) continue;
      final r = _rMap[i.restaurantId];
      if (r == null || !_restaurantOk(r, p) || !_dietOk(i, p)) continue;
      if (p.budget != null && i.price > p.budget!) continue;

      final wantsDrink = p.cravings.contains('drink');
      final wantsSweet = p.cravings.contains('sweet');
      if (i.has(FoodTag.drink) && !wantsDrink) continue;
      if (i.has(FoodTag.sweet) && !wantsSweet && p.cravings.isNotEmpty) continue;

      double score = 0;
      final reasons = <String>[];

      final cuisineHits = r.cuisines.where(p.cuisines.contains).toList();
      if (p.cuisines.isNotEmpty) {
        if (cuisineHits.isEmpty) continue;
        score += 3;
        reasons.add(cuisineHits.first);
      }

      if (p.cravings.isNotEmpty) {
        final hits = p.cravings.where((c) => _cravingMatch(i, c)).toList();
        if (hits.isEmpty) continue;
        score += 2.5 * hits.length;
        reasons.add(hits.map(_cravingLabel).join(' & '));
      }

      if (p.budget != null) {
        final ratio = i.price / p.budget!;
        score += ratio >= 0.4 ? 1.0 : 0.5; // good use of budget without overspending
        reasons.add('Within budget');
      }

      if (p.restrictions.isNotEmpty) reasons.add('Fits your diet');
      if (p.mode == 'delivery') score += (60 - r.deliveryMinutes.clamp(0, 60)) / 60; // faster delivery first
      if (i.has(FoodTag.side) && p.goal != 'surprise') score -= 1.2; // prefer mains
      if (i.has(FoodTag.sharing)) score -= 0.4;
      scored.add(ItemRecommendation(i, r, score, reasons));
    }

    scored.sort((a, b) {
      final c = b.score.compareTo(a.score);
      return c != 0 ? c : a.item.price.compareTo(b.item.price);
    });

    // Diversity: at most 2 dishes per restaurant in the top list.
    final perRestaurant = <String, int>{};
    final topItems = <ItemRecommendation>[];
    for (final s in scored) {
      final n = perRestaurant[s.restaurant.id] ?? 0;
      if (n >= 2) continue;
      perRestaurant[s.restaurant.id] = n + 1;
      topItems.add(s);
      if (topItems.length >= limit) break;
    }

    final byRestaurant = <String, List<ItemRecommendation>>{};
    for (final s in scored) {
      byRestaurant.putIfAbsent(s.restaurant.id, () => []).add(s);
    }
    final rest = byRestaurant.entries.map((e) {
      final r = _rMap[e.key]!;
      final list = e.value;
      final best = list.map((s) => s.score).reduce((a, b) => a > b ? a : b);
      final score = best + (list.length.clamp(0, 6)) * 0.4;
      final reasons = <String>[
        if (p.cuisines.isNotEmpty) ...r.cuisines.where(p.cuisines.contains).take(1),
        '${list.length} matching dish${list.length == 1 ? '' : 'es'}',
        if (p.mode == 'delivery') '${r.deliveryMinutes} min delivery',
      ];
      return RestaurantRecommendation(r, score, reasons, list.map((s) => s.item).toList());
    }).toList()
      ..sort((a, b) => b.score.compareTo(a.score));

    return (topItems, rest.take(limit).toList());
  }

  static String _cravingLabel(String c) => switch (c) {
        'chicken' => 'Chicken',
        'beef' => 'Meat',
        'seafood' => 'Seafood',
        'vegetarian' => 'Veggie',
        'sweet' => 'Sweet',
        'light' => 'Light',
        'spicy' => 'Spicy',
        'drink' => 'Drink',
        _ => c,
      };
}

/// Extracts preferences from free text (English, Arabic and Franco-Arabic keywords).
class FreeTextParser {
  final List<String> knownCuisines;
  final List<String> knownAreas;
  FreeTextParser({required this.knownCuisines, required this.knownAreas});

  static const _cuisineWords = {
    'Pizza & Italian': ['pizza', 'pasta', 'italian', 'بيتزا', 'مكرونة', 'باستا'],
    'Burgers & Sandwiches': ['burger', 'sandwich', 'smash', 'برجر', 'ساندوتش', 'سندوتش'],
    'Egyptian': ['egyptian', 'koshary', 'koshari', 'foul', 'ful', 'falafel', 'taameya', 'molokhia', 'masry', 'مصري', 'كشري', 'فول', 'طعمية', 'ملوخية'],
    'Street Food': ['street', 'hawawshi', 'shawerma', 'shawarma', 'حواوشي', 'شاورما'],
    'Grills': ['grill', 'kofta', 'kebab', 'bbq', 'مشويات', 'كفتة', 'كباب', 'mashwy', 'mashawi'],
    'Desserts & Bakery': ['dessert', 'cake', 'bakery', 'chocolate', 'eclair', 'حلويات', 'تورتة', 'جاتوه'],
    'Breakfast': ['breakfast', 'فطار', 'fetar'],
  };

  static const _cravingWords = {
    'chicken': ['chicken', 'فراخ', 'دجاج', 'frakh', 'fera5', 'fra5'],
    'beef': ['beef', 'meat', 'لحمة', 'لحم', 'la7ma', 'lahma'],
    'seafood': ['seafood', 'fish', 'shrimp', 'سمك', 'جمبري', 'sea food'],
    'vegetarian': ['veggie', 'vegetarian', 'نباتي'],
    'sweet': ['sweet', 'dessert', 'حلو', '7elw', 'helw'],
    'light': ['light', 'healthy', 'diet', 'خفيف', 'دايت'],
    'spicy': ['spicy', 'hot', 'حراق', 'حار', '7arra2'],
    'drink': ['drink', 'juice', 'soda', 'عصير', 'مشروب'],
  };

  static const _restrictionWords = {
    Restriction.vegan: ['vegan'],
    Restriction.vegetarian: ['vegetarian', 'نباتي', 'no meat'],
    Restriction.noGluten: ['gluten', 'celiac', 'جلوتين'],
    Restriction.noDairy: ['dairy', 'lactose', 'ألبان', 'لاكتوز'],
    Restriction.noNuts: ['nut', 'peanut', 'مكسرات'],
    Restriction.noEgg: ['egg', 'بيض'],
    Restriction.noSeafood: ['no seafood', 'shellfish', 'no fish'],
    Restriction.noSpicy: ['not spicy', 'no spicy', 'mild', 'مش حراق'],
  };

  static const _modeWords = {
    'delivery': ['deliver', 'delivery', 'home', 'توصيل', 'دليفري', 'delivary'],
    'takeaway': ['takeaway', 'take away', 'pickup', 'pick up', 'تيك اواي', 'تيك أواي', 'استلام'],
    'dine_in': ['dine', 'eat in', 'restaurant', 'في المطعم', 'اقعد'],
  };

  /// Applies whatever it recognizes to [p]; returns the names of fields set.
  Set<String> applyTo(FoodPreferences p, String text) {
    final t = text.toLowerCase();
    final set = <String>{};

    _cuisineWords.forEach((cuisine, words) {
      if (knownCuisines.contains(cuisine) && words.any(t.contains)) {
        p.cuisines.add(cuisine);
        set.add('cuisines');
      }
    });
    for (final c in knownCuisines) {
      if (t.contains(c.toLowerCase())) {
        p.cuisines.add(c);
        set.add('cuisines');
      }
    }

    final negative = RegExp(r"\b(no|not|without|allerg|can't|cannot|بدون|مش|من غير)").hasMatch(t);
    _restrictionWords.forEach((r, words) {
      final needsNegation = r.startsWith('no_') && !words.any((w) => w.startsWith('no ') || w.startsWith('not ') || w == 'mild' || w == 'celiac' || w == 'lactose' || w.startsWith('مش'));
      if (words.any(t.contains) && (!needsNegation || negative)) {
        p.restrictions.add(r);
        set.add('restrictions');
      }
    });

    _cravingWords.forEach((c, words) {
      if (words.any(t.contains)) {
        // "no spicy" / "not spicy" is a restriction, not a craving.
        if (c == 'spicy' && p.restrictions.contains(Restriction.noSpicy)) return;
        if (c == 'seafood' && p.restrictions.contains(Restriction.noSeafood)) return;
        if (c == 'vegetarian' && p.restrictions.contains(Restriction.vegetarian)) return;
        p.cravings.add(c);
        set.add('cravings');
      }
    });

    _modeWords.forEach((m, words) {
      if (words.any(t.contains)) {
        p.mode = m;
        set.add('mode');
      }
    });

    for (final a in knownAreas) {
      if (t.contains(a.toLowerCase())) {
        p.area = a;
        set.add('area');
      }
    }

    final money = RegExp(r'(\d{2,5})').allMatches(t).map((m) => double.parse(m.group(1)!)).toList();
    if (money.isNotEmpty) {
      p.budget = money.reduce((a, b) => a > b ? a : b);
      set.add('budget');
    }
    if (RegExp(r'(no limit|any budget|مفيش ميزانية|any price)').hasMatch(t)) {
      p.budget = null;
      set.add('budget');
    }
    return set;
  }
}
