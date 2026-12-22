import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app/config.dart';
import 'app/navigation.dart';
import 'app/theme.dart';
import 'firebase_options.dart';
import 'pages/admin/admin_dashboard_page.dart';
import 'pages/auth/login_page.dart';
import 'pages/shell_page.dart';
import 'pages/splash_page.dart';
import 'pages/welcome_animation_page.dart';
import 'services/auth_service.dart';
import 'services/catalog_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  String? initError;
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    if (AppConfig.useEmulator) {
      await FirebaseAuth.instance.useAuthEmulator(AppConfig.emulatorHost, 9099);
      FirebaseFirestore.instance.useFirestoreEmulator(AppConfig.emulatorHost, 8080);
      try {
        await FirebaseStorage.instance.useStorageEmulator(AppConfig.emulatorHost, 9199);
      } catch (e) {
        debugPrint('Storage emulator not available: $e'); // pictures fall back to inline copies
      }
      debugPrint('Using Firebase emulators on ${AppConfig.emulatorHost}');
    }
    AuthService.instance.start();
    CatalogStore.instance.start();
  } catch (e) {
    initError = e.toString();
    debugPrint('Firebase initialization failed: $e');
  }
  runApp(TawsilaApp(initError: initError));
}

class TawsilaApp extends StatelessWidget {
  final String? initError;
  const TawsilaApp({super.key, this.initError});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: appNavigatorKey,
      debugShowCheckedModeBanner: false,
      title: AppConfig.appName,
      theme: buildAppTheme(),
      home: initError != null ? _InitErrorPage(error: initError!) : const AuthGate(),
    );
  }
}

/// Routes the user based on auth state and role.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = AuthService.instance;
    return ListenableBuilder(
      listenable: auth,
      builder: (context, _) {
        final Widget page;
        if (!auth.ready) {
          page = const SplashPage(key: ValueKey('splash'));
        } else if (!auth.isSignedIn) {
          page = const LoginPage(key: ValueKey('login'));
        } else if (auth.showWelcome) {
          page = WelcomeAnimationPage(
            key: const ValueKey('welcome'),
            firstName: auth.user?.firstName ?? '',
            onDone: auth.finishWelcome,
          );
        } else if (auth.isAdmin) {
          page = const AdminDashboardPage(key: ValueKey('admin'));
        } else {
          page = const ShellPage(key: ValueKey('shell'));
        }
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 450),
          switchInCurve: Curves.easeOutCubic,
          child: page,
        );
      },
    );
  }
}

class _InitErrorPage extends StatelessWidget {
  final String error;
  const _InitErrorPage({required this.error});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.cloud_off_rounded, size: 64, color: AppColors.primary),
              const SizedBox(height: 16),
              const Text('Could not connect to the server', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text(kDebugMode ? error : 'Please check your connection and restart the app.',
                  textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
            ]),
          ),
        ),
      );
}
