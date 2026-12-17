import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'common.dart';

/// Animated splash: logo (app_icon.png) scales/fades in over a breathing glow,
/// then the wordmark rises. One-shot controller so the tree settles.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  static const duration = Duration(milliseconds: 1500);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: SplashScreen.duration,
  )..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final logoIn = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0, 0.55, curve: Curves.easeOutBack),
    );
    final logoFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0, 0.35, curve: Curves.easeOut),
    );
    final glowIn = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.05, 0.65, curve: Curves.easeOut),
    );
    final titleIn = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.4, 0.85, curve: Curves.easeOutCubic),
    );
    final subIn = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.55, 1, curve: Curves.easeOut),
    );

    return Scaffold(
      backgroundColor: kPaper,
      body: Stack(
        children: [
          const Positioned.fill(child: AuroraBackground()),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedBuilder(
                  animation: _controller,
                  builder: (context, child) {
                    final t = glowIn.value;
                    final breath =
                        0.85 + 0.15 * math.sin(_controller.value * math.pi * 2);
                    return Stack(
                      alignment: Alignment.center,
                      children: [
                        Transform.scale(
                          scale: (0.7 + 0.35 * t) * breath,
                          child: Container(
                            width: 190,
                            height: 190,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: [
                                  kCyan.withValues(alpha: 0.34 * t),
                                  kViolet.withValues(alpha: 0.18 * t),
                                  kCyan.withValues(alpha: 0),
                                ],
                                stops: const [0, 0.5, 1],
                              ),
                            ),
                          ),
                        ),
                        Transform.scale(
                          scale: 0.62 + 0.38 * logoIn.value,
                          child: Opacity(
                            opacity: logoFade.value.clamp(0.0, 1.0),
                            child: child,
                          ),
                        ),
                      ],
                    );
                  },
                  child: Container(
                    width: 132,
                    height: 132,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(34),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.16),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: kCyan.withValues(alpha: 0.32),
                          blurRadius: 34,
                          spreadRadius: 2,
                        ),
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.55),
                          blurRadius: 20,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(33),
                      child: Image.asset(
                        'assets/icon/app_icon.png',
                        fit: BoxFit.cover,
                        filterQuality: FilterQuality.high,
                        semanticLabel: 'Logo Cash+',
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                AnimatedBuilder(
                  animation: titleIn,
                  builder: (context, child) => Opacity(
                    opacity: titleIn.value.clamp(0.0, 1.0),
                    child: Transform.translate(
                      offset: Offset(0, 14 * (1 - titleIn.value)),
                      child: child,
                    ),
                  ),
                  child: const Text(
                    'Cash+',
                    style: TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.1,
                      color: kInk,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                AnimatedBuilder(
                  animation: subIn,
                  builder: (context, child) => Opacity(
                    opacity: subIn.value.clamp(0.0, 1.0),
                    child: child,
                  ),
                  child: const Text(
                    'Uang rapi, tanpa catat manual.',
                    style: TextStyle(fontSize: 13, color: kMuted),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
