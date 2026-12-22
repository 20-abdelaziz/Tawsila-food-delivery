import 'package:flutter/material.dart';

import '../app/config.dart';
import '../app/theme.dart';
import '../utilities/app_assets.dart';

/// The Tawsila mark: the delivery-rider logo on its dark rounded tile.
class AppLogo extends StatelessWidget {
  final double size;
  final bool showWordmark;
  final bool light;

  const AppLogo({super.key, this.size = 56, this.showWordmark = false, this.light = false});

  @override
  Widget build(BuildContext context) {
    final mark = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.brandDark,
        borderRadius: BorderRadius.circular(size * 0.22),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: size * 0.18, offset: Offset(0, size * 0.06)),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(AppAssets.logoIcon, fit: BoxFit.cover, filterQuality: FilterQuality.medium),
    );
    if (!showWordmark) return Semantics(label: '${AppConfig.appName} logo', child: mark);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        mark,
        SizedBox(width: size * 0.22),
        Text(
          AppConfig.appName,
          style: TextStyle(
            fontFamily: 'OpenSans',
            fontWeight: FontWeight.w700,
            fontSize: size * 0.52,
            letterSpacing: -0.5,
            color: light ? Colors.white : AppColors.ink,
          ),
        ),
      ],
    );
  }
}

/// The full Tawsila logo (rider + wordmark), drawn on the logo's own dark background.
class AppLogoFull extends StatelessWidget {
  final double width;
  final double radius;

  /// Fades the artwork's edges so it blends into any dark background.
  final bool fadeEdges;

  const AppLogoFull({super.key, this.width = 280, this.radius = 24, this.fadeEdges = false});

  @override
  Widget build(BuildContext context) {
    Widget img = Image.asset(AppAssets.logo, width: width, fit: BoxFit.contain, filterQuality: FilterQuality.medium);
    if (fadeEdges) {
      img = ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (rect) => const RadialGradient(
          radius: 0.75,
          colors: [Colors.white, Colors.white, Colors.transparent],
          stops: [0, 0.78, 1],
        ).createShader(rect),
        child: img,
      );
    } else {
      img = ClipRRect(borderRadius: BorderRadius.circular(radius), child: img);
    }
    return Semantics(label: '${AppConfig.appName} logo', child: img);
  }
}
