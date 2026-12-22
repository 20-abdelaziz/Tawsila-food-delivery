/// Service modes a restaurant can offer.
class ServiceMode {
  ServiceMode._();
  static const delivery = 'delivery';
  static const takeaway = 'takeaway';
  static const dineIn = 'dine_in';
  static const all = [delivery, takeaway, dineIn];

  static String label(String mode) => switch (mode) {
        delivery => 'Delivery',
        takeaway => 'Takeaway',
        dineIn => 'Dine-in',
        _ => mode,
      };
}

class Restaurant {
  final String id;
  final String name;
  final String imgUrl;
  final List<String> cuisines;
  final String area;
  final List<String> deliveryAreas;
  final double deliveryFee;
  final int deliveryMinutes;
  final List<String> services;
  final String description;
  final bool active;
  final int sortOrder;

  const Restaurant({
    required this.id,
    required this.name,
    required this.imgUrl,
    this.cuisines = const [],
    this.area = '',
    this.deliveryAreas = const [],
    this.deliveryFee = 0,
    this.deliveryMinutes = 30,
    this.services = ServiceMode.all,
    this.description = '',
    this.active = true,
    this.sortOrder = 0,
  });

  bool offers(String mode) => services.contains(mode);

  bool deliversTo(String area) {
    final a = area.toLowerCase();
    return this.area.toLowerCase() == a || deliveryAreas.any((d) => d.toLowerCase() == a);
  }

  factory Restaurant.fromMap(String id, Map<String, dynamic> m) => Restaurant(
        id: id,
        name: (m['name'] ?? '') as String,
        imgUrl: (m['imgUrl'] ?? '') as String,
        cuisines: List<String>.from(m['cuisines'] ?? const []),
        area: (m['area'] ?? '') as String,
        deliveryAreas: List<String>.from(m['deliveryAreas'] ?? const []),
        deliveryFee: ((m['deliveryFee'] ?? 0) as num).toDouble(),
        deliveryMinutes: ((m['deliveryMinutes'] ?? 30) as num).toInt(),
        services: List<String>.from(m['services'] ?? ServiceMode.all),
        description: (m['description'] ?? '') as String,
        active: (m['active'] ?? true) as bool,
        sortOrder: ((m['sortOrder'] ?? 0) as num).toInt(),
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'imgUrl': imgUrl,
        'cuisines': cuisines,
        'area': area,
        'deliveryAreas': deliveryAreas,
        'deliveryFee': deliveryFee,
        'deliveryMinutes': deliveryMinutes,
        'services': services,
        'description': description,
        'active': active,
        'sortOrder': sortOrder,
      };

  Restaurant copyWith({
    String? name,
    String? imgUrl,
    List<String>? cuisines,
    String? area,
    List<String>? deliveryAreas,
    double? deliveryFee,
    int? deliveryMinutes,
    List<String>? services,
    String? description,
    bool? active,
    int? sortOrder,
  }) =>
      Restaurant(
        id: id,
        name: name ?? this.name,
        imgUrl: imgUrl ?? this.imgUrl,
        cuisines: cuisines ?? this.cuisines,
        area: area ?? this.area,
        deliveryAreas: deliveryAreas ?? this.deliveryAreas,
        deliveryFee: deliveryFee ?? this.deliveryFee,
        deliveryMinutes: deliveryMinutes ?? this.deliveryMinutes,
        services: services ?? this.services,
        description: description ?? this.description,
        active: active ?? this.active,
        sortOrder: sortOrder ?? this.sortOrder,
      );
}
