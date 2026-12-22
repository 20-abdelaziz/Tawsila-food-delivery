import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../app/theme.dart';

/// Displays an image from an asset path, a data: URI or a network URL,
/// with a shimmer while loading and a friendly fallback on error.
class SmartImage extends StatelessWidget {
  final String src;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final IconData fallbackIcon;

  const SmartImage(
    this.src, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
    this.fallbackIcon = Icons.restaurant_rounded,
  });

  static final Map<String, Uint8List> _dataCache = {};

  Widget _fallback() => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [AppColors.primary.withValues(alpha: 0.10), AppColors.accent.withValues(alpha: 0.16)],
          ),
        ),
        child: Icon(fallbackIcon, color: AppColors.primary.withValues(alpha: 0.6), size: 32),
      );

  @override
  Widget build(BuildContext context) {
    Widget img;
    if (src.isEmpty) {
      img = _fallback();
    } else if (src.startsWith('assets/')) {
      img = Image.asset(src, width: width, height: height, fit: fit, errorBuilder: (_, __, ___) => _fallback());
    } else if (src.startsWith('data:image')) {
      final bytes = _dataCache.putIfAbsent(src, () {
        try {
          return base64Decode(src.substring(src.indexOf(',') + 1));
        } catch (_) {
          return Uint8List(0);
        }
      });
      img = bytes.isEmpty
          ? _fallback()
          : Image.memory(bytes, width: width, height: height, fit: fit, errorBuilder: (_, __, ___) => _fallback());
    } else {
      img = Image.network(
        src,
        width: width,
        height: height,
        fit: fit,
        // Lets the web build show images from hosts that don't send CORS headers.
        webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
        frameBuilder: (context, child, frame, wasSync) {
          if (wasSync) return child;
          return AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            child: frame == null ? Shimmer(width: width, height: height) : child,
          );
        },
        errorBuilder: (_, __, ___) => _fallback(),
      );
    }
    if (borderRadius != null) img = ClipRRect(borderRadius: borderRadius!, child: img);
    return img;
  }
}

/// Lightweight shimmering placeholder.
class Shimmer extends StatefulWidget {
  final double? width;
  final double? height;
  final BorderRadius borderRadius;
  const Shimmer({super.key, this.width, this.height, this.borderRadius = BorderRadius.zero});

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.value * 3 - 1;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: widget.borderRadius,
            gradient: LinearGradient(
              begin: Alignment(t - 1, 0),
              end: Alignment(t + 1, 0),
              colors: const [Color(0xFFEDEAE6), Color(0xFFF8F6F3), Color(0xFFEDEAE6)],
            ),
          ),
        );
      },
    );
  }
}

/// Fades and slides its child in, optionally after a staggered delay.
class FadeInUp extends StatefulWidget {
  final Widget child;
  final Duration delay;
  final double offset;
  const FadeInUp({super.key, required this.child, this.delay = Duration.zero, this.offset = 18});

  /// Stagger helper for lists: caps the delay so long lists still feel fast.
  static Duration stagger(int index, {int stepMs = 45, int maxMs = 400}) =>
      Duration(milliseconds: (index * stepMs).clamp(0, maxMs));

  @override
  State<FadeInUp> createState() => _FadeInUpState();
}

class _FadeInUpState extends State<FadeInUp> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 450));
  late final Animation<double> _a = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);

  @override
  void initState() {
    super.initState();
    if (widget.delay == Duration.zero) {
      _c.forward();
    } else {
      Future.delayed(widget.delay, () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _a,
      child: widget.child,
      builder: (context, child) => Opacity(
        opacity: _a.value,
        child: Transform.translate(offset: Offset(0, (1 - _a.value) * widget.offset), child: child),
      ),
    );
  }
}

/// Scales down slightly while pressed — tactile feedback for cards and buttons.
class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final BorderRadius borderRadius;
  const Pressable({super.key, required this.child, this.onTap, this.borderRadius = const BorderRadius.all(Radius.circular(16))});

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: _down ? 0.97 : 1,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      child: Material(
        color: Colors.transparent,
        borderRadius: widget.borderRadius,
        child: InkWell(
          borderRadius: widget.borderRadius,
          onTap: widget.onTap,
          onTapDown: (_) => _set(true),
          onTapUp: (_) => _set(false),
          onTapCancel: () => _set(false),
          child: widget.child,
        ),
      ),
    );
  }
}

/// Centers content and limits its width on large screens.
class MaxWidth extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  const MaxWidth({super.key, required this.child, this.maxWidth = 1100});

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: SizedBox(width: double.infinity, child: child),
        ),
      );
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final Widget? action;
  const EmptyState({super.key, required this.icon, required this.title, this.message = '', this.action});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: FadeInUp(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.10), shape: BoxShape.circle),
                child: Icon(icon, size: 44, color: AppColors.primary),
              ),
              const SizedBox(height: 20),
              Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge!.copyWith(fontWeight: FontWeight.w700)),
              if (message.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(message, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
              ],
              if (action != null) ...[const SizedBox(height: 20), action!],
            ],
          ),
        ),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String title;
  final Widget? trailing;
  const SectionTitle(this.title, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          children: [
            Expanded(
              child: Text(title, style: Theme.of(context).textTheme.titleLarge!.copyWith(fontWeight: FontWeight.w700)),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      );
}

/// Compact +/- quantity control.
class QuantityStepper extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;
  final bool compact;
  const QuantityStepper({super.key, required this.value, required this.onChanged, this.min = 1, this.max = 50, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final d = compact ? 30.0 : 38.0;
    Widget btn(IconData icon, VoidCallback? onTap, String tooltip) => Tooltip(
          message: tooltip,
          child: Material(
            color: onTap == null ? Colors.grey.shade200 : AppColors.primary.withValues(alpha: 0.12),
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: SizedBox.square(
                dimension: d,
                child: Icon(icon, size: compact ? 16 : 20, color: onTap == null ? Colors.grey : AppColors.primary),
              ),
            ),
          ),
        );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        btn(min == 0 && value <= 1 ? Icons.delete_outline : Icons.remove,
            value > min ? () => onChanged(value - 1) : null, value <= 1 && min == 0 ? 'Remove' : 'Decrease'),
        SizedBox(
          width: compact ? 30 : 40,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
            child: Text('$value',
                key: ValueKey(value),
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: compact ? 14 : 17)),
          ),
        ),
        btn(Icons.add, value < max ? () => onChanged(value + 1) : null, 'Increase'),
      ],
    );
  }
}

/// A small rounded label.
class Pill extends StatelessWidget {
  final String text;
  final IconData? icon;
  final Color color;
  const Pill(this.text, {super.key, this.icon, this.color = AppColors.primary});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[Icon(icon, size: 14, color: color), const SizedBox(width: 4)],
            Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 12)),
          ],
        ),
      );
}

void showAppSnack(BuildContext context, String message, {bool error = false, SnackBarAction? action}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Row(children: [
        Icon(error ? Icons.error_outline : Icons.check_circle_outline, color: error ? const Color(0xFFFF8A80) : const Color(0xFF7CE3A9)),
        const SizedBox(width: 10),
        Expanded(child: Text(message)),
      ]),
      action: action,
      duration: Duration(milliseconds: error ? 4000 : 2200),
    ));
}

Future<bool> confirmDialog(BuildContext context, {required String title, required String message, String confirm = 'Confirm', bool destructive = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: destructive ? AppColors.danger : AppColors.primary),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirm),
        ),
      ],
    ),
  );
  return r ?? false;
}
