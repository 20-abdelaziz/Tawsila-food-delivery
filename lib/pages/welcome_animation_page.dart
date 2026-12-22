import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../widgets/app_logo.dart';

/// Played once right after a successful login / signup: the Tawsila rider
/// races in, greets the user, then speeds off to reveal the app.
class WelcomeAnimationPage extends StatefulWidget {
  final String firstName;
  final VoidCallback onDone;

  const WelcomeAnimationPage({super.key, required this.firstName, required this.onDone});

  @override
  State<WelcomeAnimationPage> createState() => _WelcomeAnimationPageState();
}

class _WelcomeAnimationPageState extends State<WelcomeAnimationPage> with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 3400))
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) _finish();
      });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Respect the system "reduce motion" setting.
      if (MediaQuery.of(context).disableAnimations) _c.duration = const Duration(milliseconds: 1200);
      _c.forward();
    });
  }

  void _finish() {
    if (_done) return;
    _done = true;
    widget.onDone();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  // Progress of [t] inside the window [a, b], eased with [curve].
  double _seg(double t, double a, double b, [Curve curve = Curves.linear]) =>
      curve.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final logoWidth = math.min(size.width * 0.78, 420.0);
    final name = widget.firstName.trim();

    return Scaffold(
      backgroundColor: AppColors.brandDark,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _finish, // tap anywhere to skip
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = _c.value;
            final enter = _seg(t, 0.04, 0.38, Curves.easeOutCubic); // ride in
            final settle = _seg(t, 0.30, 0.46, Curves.easeOutBack); // lean back upright
            final exit = _seg(t, 0.76, 0.96, Curves.easeInCubic); // speed off
            final text = _seg(t, 0.40, 0.58, Curves.easeOut);
            final textOut = _seg(t, 0.74, 0.86);
            final glow = _seg(t, 0.0, 0.35, Curves.easeOut);
            final road = _seg(t, 0.28, 0.56, Curves.easeInOutCubic);
            final fadeOut = _seg(t, 0.90, 1.0);

            final dx = (1 - enter) * -(size.width * 0.5 + logoWidth) + exit * (size.width * 0.5 + logoWidth);
            final lean = (1 - settle) * -0.05 + exit * -0.04;
            // Speed lines are visible while the rider is moving.
            final speed = (enter < 1 ? 1 - enter : 0.0) + exit;

            return Opacity(
              opacity: 1 - fadeOut,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Warm glow behind the logo.
                  Center(
                    child: Container(
                      width: logoWidth * 1.6 * (0.6 + 0.4 * glow),
                      height: logoWidth * 1.6 * (0.6 + 0.4 * glow),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(colors: [
                          AppColors.primary.withValues(alpha: 0.28 * glow * (1 - exit)),
                          AppColors.primary.withValues(alpha: 0),
                        ]),
                      ),
                    ),
                  ),
                  // Speed lines.
                  CustomPaint(painter: _SpeedLinesPainter(progress: t, intensity: speed.clamp(0.0, 1.0))),
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Transform.translate(
                        offset: Offset(dx, 0),
                        child: Transform.rotate(angle: lean, child: AppLogoFull(width: logoWidth, fadeEdges: true)),
                      ),
                      // Road line drawn under the rider.
                      SizedBox(
                        width: logoWidth,
                        height: 4,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: road * (1 - exit),
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(4),
                                gradient: LinearGradient(colors: [
                                  AppColors.primary.withValues(alpha: 0),
                                  AppColors.primary,
                                  AppColors.primary.withValues(alpha: 0),
                                ]),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 28),
                      Opacity(
                        opacity: text * (1 - textOut),
                        child: Transform.translate(
                          offset: Offset(0, 16 * (1 - text)),
                          child: Column(children: [
                            Text(
                              name.isEmpty ? 'Welcome!' : 'Welcome, $name!',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              "Let's get you something delicious",
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 16),
                            ),
                          ]),
                        ),
                      ),
                    ],
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 32,
                    child: Opacity(
                      opacity: 0.5 * text * (1 - textOut),
                      child: const Text('Tap to skip', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 13)),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SpeedLinesPainter extends CustomPainter {
  final double progress;
  final double intensity;

  _SpeedLinesPainter({required this.progress, required this.intensity});

  static final _lines = List.generate(14, (i) {
    final r = math.Random(i * 7919);
    return (y: 0.32 + r.nextDouble() * 0.36, len: 0.12 + r.nextDouble() * 0.22, speed: 1.2 + r.nextDouble() * 1.6, phase: r.nextDouble());
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (intensity <= 0.01) return;
    for (final l in _lines) {
      // Lines stream from right to left, wrapping around.
      final x = (1.2 - ((progress * l.speed * 2 + l.phase) % 1.4)) * size.width;
      final len = l.len * size.width;
      final y = l.y * size.height;
      final paint = Paint()
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(colors: [
          AppColors.primary.withValues(alpha: 0.85 * intensity),
          AppColors.primary.withValues(alpha: 0),
        ]).createShader(Rect.fromLTWH(x, y - 2, len, 4));
      canvas.drawLine(Offset(x, y), Offset(x + len, y), paint);
    }
  }

  @override
  bool shouldRepaint(_SpeedLinesPainter old) => old.progress != progress || old.intensity != intensity;
}
