class UserRole {
  UserRole._();
  static const customer = 'customer';
  static const admin = 'admin';
}

class AppUser {
  final String uid;
  final String email;
  final String firstName;
  final String lastName;
  final String phone;
  final String role;
  final String street;
  final String area;
  final String city;
  final List<String> favorites;
  final bool newsletter;

  /// Profile picture: a Firebase Storage download URL, a small `data:` image,
  /// or empty for the default avatar.
  final String photoUrl;

  const AppUser({
    required this.uid,
    required this.email,
    this.firstName = '',
    this.lastName = '',
    this.phone = '',
    this.role = UserRole.customer,
    this.street = '',
    this.area = '',
    this.city = '',
    this.favorites = const [],
    this.newsletter = false,
    this.photoUrl = '',
  });

  bool get hasPhoto => photoUrl.isNotEmpty;

  bool get isAdmin => role == UserRole.admin;

  String get fullName {
    final n = '$firstName $lastName'.trim();
    return n.isEmpty ? email.split('@').first : n;
  }

  String get initials {
    final parts = fullName.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }

  bool get hasAddress => street.trim().isNotEmpty && city.trim().isNotEmpty;

  String get formattedAddress =>
      [street, area, city].where((s) => s.trim().isNotEmpty).join(', ');

  factory AppUser.fromMap(String uid, Map<String, dynamic> m) => AppUser(
        uid: uid,
        email: (m['email'] ?? '') as String,
        firstName: (m['firstName'] ?? '') as String,
        lastName: (m['lastName'] ?? '') as String,
        phone: (m['phone'] ?? '') as String,
        role: (m['role'] ?? UserRole.customer) as String,
        street: (m['street'] ?? '') as String,
        area: (m['area'] ?? '') as String,
        city: (m['city'] ?? '') as String,
        favorites: List<String>.from(m['favorites'] ?? const []),
        newsletter: (m['newsletter'] ?? false) as bool,
        photoUrl: (m['photoUrl'] ?? '') as String,
      );

  /// Fields a user is allowed to edit on their own profile.
  Map<String, dynamic> profileMap() => {
        'firstName': firstName,
        'lastName': lastName,
        'phone': phone,
        'street': street,
        'area': area,
        'city': city,
        'newsletter': newsletter,
      };

  AppUser copyWith({
    String? firstName,
    String? lastName,
    String? phone,
    String? street,
    String? area,
    String? city,
    List<String>? favorites,
    bool? newsletter,
    String? photoUrl,
  }) =>
      AppUser(
        uid: uid,
        email: email,
        role: role,
        firstName: firstName ?? this.firstName,
        lastName: lastName ?? this.lastName,
        phone: phone ?? this.phone,
        street: street ?? this.street,
        area: area ?? this.area,
        city: city ?? this.city,
        favorites: favorites ?? this.favorites,
        newsletter: newsletter ?? this.newsletter,
        photoUrl: photoUrl ?? this.photoUrl,
      );
}
