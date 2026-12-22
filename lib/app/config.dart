import 'package:intl/intl.dart';

/// Central app-wide configuration.
class AppConfig {
  AppConfig._();

  static const String appName = 'Tawsila';
  static const String tagline = 'Good food, found fast';

  /// Accounts that receive the `admin` role when they register.
  /// Keep this list in sync with `isAdminEmail()` in `firestore.rules`.
  static const List<String> adminEmails = ['admin@tawsila.app'];

  /// Run with `--dart-define=USE_EMULATOR=true` to use the local
  /// Firebase Emulator Suite (Auth :9099, Firestore :8080).
  static const bool useEmulator = bool.fromEnvironment('USE_EMULATOR');
  static const String emulatorHost =
      String.fromEnvironment('EMULATOR_HOST', defaultValue: 'localhost');

  static const String currency = 'EGP';
  static const String supportPhone = '+20 2 1234 5678';
  static const String supportEmail = 'support@tawsila.app';

  /// Flat service fee added to every order (EGP).
  static const double serviceFee = 5;

  static bool isAdminEmail(String? email) =>
      email != null && adminEmails.contains(email.trim().toLowerCase());
}

final NumberFormat _money = NumberFormat('#,##0.##', 'en_US');

/// Formats an amount as Egyptian pounds, e.g. `EGP 1,250` or `EGP 42.5`.
String formatMoney(num amount) => '${AppConfig.currency} ${_money.format(amount)}';

/// Rounds to 2 decimals to avoid floating point drift in totals.
double round2(num v) => (v * 100).roundToDouble() / 100;
