import 'package:flutter/material.dart';

import '../../app/config.dart';
import '../../app/theme.dart';
import '../../widgets/app_logo.dart';
import '../../widgets/common.dart';

/// Shared layout for login / signup / reset: brand panel on wide screens,
/// gradient header on phones.
class AuthScaffold extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;
  final bool showBack;

  const AuthScaffold({super.key, required this.title, required this.subtitle, required this.child, this.showBack = false});

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final form = Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: FadeInUp(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!wide) ...[
                  const Center(child: AppLogoFull(width: 200, radius: 20)),
                  const SizedBox(height: 20),
                ],
                Text(title, textAlign: wide ? TextAlign.start : TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium!.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Text(subtitle, textAlign: wide ? TextAlign.start : TextAlign.center, style: const TextStyle(color: AppColors.muted, fontSize: 15)),
                const SizedBox(height: 28),
                child,
              ],
            ),
          ),
        ),
      ),
    );

    return Scaffold(
      appBar: showBack
          ? AppBar(
              backgroundColor: Colors.transparent,
              // On wide screens the back button sits on the dark brand panel.
              foregroundColor: wide ? Colors.white : AppColors.ink,
            )
          : null,
      extendBodyBehindAppBar: true,
      body: wide
          ? Row(
              children: [
                Expanded(
                  child: Container(
                    decoration: const BoxDecoration(gradient: AppColors.darkGradient),
                    padding: const EdgeInsets.all(56),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const AppLogoFull(width: 340, radius: 28),
                        const SizedBox(height: 20),
                        Text(AppConfig.tagline, style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 20)),
                        const SizedBox(height: 36),
                        for (final f in const [
                          (Icons.storefront_rounded, 'Top restaurants across Cairo'),
                          (Icons.smart_toy_rounded, 'A food assistant that finds your perfect meal'),
                          (Icons.delivery_dining_rounded, 'Delivery, takeaway or dine-in with live order tracking'),
                        ])
                          Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: Row(children: [
                              Icon(f.$1, color: AppColors.primary),
                              const SizedBox(width: 12),
                              Expanded(child: Text(f.$2, style: const TextStyle(color: Colors.white, fontSize: 16))),
                            ]),
                          ),
                      ],
                    ),
                  ),
                ),
                Expanded(child: form),
              ],
            )
          : form,
    );
  }
}

String? validateEmail(String? v) {
  final s = v?.trim() ?? '';
  if (s.isEmpty) return 'Please enter your email';
  if (!RegExp(r'^[\w.+-]+@[\w-]+(\.[\w-]+)+$').hasMatch(s)) return 'Please enter a valid email';
  return null;
}

String? validateNewPassword(String? v) {
  final s = v ?? '';
  if (s.length < 8) return 'Use at least 8 characters';
  if (!RegExp(r'[A-Za-z]').hasMatch(s) || !RegExp(r'\d').hasMatch(s)) return 'Include both letters and numbers';
  return null;
}
