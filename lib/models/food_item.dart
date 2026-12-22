/// Tag vocabulary used on menu items. Used for filtering and by the assistant.
class FoodTag {
  FoodTag._();
  // What it is
  static const chicken = 'chicken';
  static const beef = 'beef';
  static const seafood = 'seafood';
  static const vegetarian = 'vegetarian';
  static const vegan = 'vegan';
  static const spicy = 'spicy';
  static const sweet = 'sweet';
  static const drink = 'drink';
  static const side = 'side';
  static const sharing = 'sharing';
  static const light = 'light';
  // Allergens
  static const gluten = 'gluten';
  static const dairy = 'dairy';
  static const nuts = 'nuts';
  static const egg = 'egg';

  static const allergens = [gluten, dairy, nuts, egg, seafood];
}

class FoodItem {
  final String id;
  final String name;
  final String imgUrl;
  final double price;
  final String restaurantId;
  final String description;
  final List<String> tags;
  final int calories;
  final int prepMinutes;
  final bool available;

  const FoodItem({
    required this.id,
    required this.name,
    required this.imgUrl,
    required this.price,
    required this.restaurantId,
    this.description = '',
    this.tags = const [],
    this.calories = 0,
    this.prepMinutes = 15,
    this.available = true,
  });

  bool has(String tag) => tags.contains(tag);

  factory FoodItem.fromMap(String id, Map<String, dynamic> m) => FoodItem(
        id: id,
        name: (m['name'] ?? '') as String,
        imgUrl: (m['imgUrl'] ?? '') as String,
        price: ((m['price'] ?? 0) as num).toDouble(),
        restaurantId: (m['restaurantId'] ?? m['categoryId'] ?? '') as String,
        description: (m['description'] ?? '') as String,
        tags: List<String>.from(m['tags'] ?? const []),
        calories: ((m['calories'] ?? 0) as num).toInt(),
        prepMinutes: ((m['prepMinutes'] ?? 15) as num).toInt(),
        available: (m['available'] ?? true) as bool,
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'imgUrl': imgUrl,
        'price': price,
        'restaurantId': restaurantId,
        'description': description,
        'tags': tags,
        'calories': calories,
        'prepMinutes': prepMinutes,
        'available': available,
      };

  FoodItem copyWith({
    String? name,
    String? imgUrl,
    double? price,
    String? restaurantId,
    String? description,
    List<String>? tags,
    int? calories,
    int? prepMinutes,
    bool? available,
  }) =>
      FoodItem(
        id: id,
        name: name ?? this.name,
        imgUrl: imgUrl ?? this.imgUrl,
        price: price ?? this.price,
        restaurantId: restaurantId ?? this.restaurantId,
        description: description ?? this.description,
        tags: tags ?? this.tags,
        calories: calories ?? this.calories,
        prepMinutes: prepMinutes ?? this.prepMinutes,
        available: available ?? this.available,
      );
}
