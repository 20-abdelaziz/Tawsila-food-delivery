import 'package:flutter/material.dart';

import '../app/config.dart';
import '../app/theme.dart';
import '../widgets/app_logo.dart';

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.darkGradient),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ScaleTransition(
                scale: Tween(begin: 0.95, end: 1.03).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
                child: const AppLogoFull(width: 260),
              ),
              const SizedBox(height: 8),
              Text(AppConfig.tagline, style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 15)),
              const SizedBox(height: 36),
              const SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(strokeWidth: 2.6, color: AppColors.primary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
