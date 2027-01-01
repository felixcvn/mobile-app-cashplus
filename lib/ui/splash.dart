import 'package:flutter/material.dart';

import 'common.dart';

/// Animated splash: logo (app_icon.png) scales/fades in, then the wordmark
/// rises. One-shot controller so the tree settles.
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
    final titleIn = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.4, 0.85, curve: Curves.easeOutCubic),
    );
    final subIn = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.55, 1, curve: Curves.easeOut),
    );

    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 48),
            AnimatedBuilder(
              animation: _controller,
              builder: (context, child) => Transform.scale(
                scale: 0.62 + 0.38 * logoIn.value,
                child: Opacity(
                  opacity: logoFade.value.clamp(0.0, 1.0),
                  child: child,
                ),
              ),
              child: Container(
                width: 124,
                height: 124,
                padding: const EdgeInsets.all(2),
                decoration: blockDecoration(kHighlight, context),
                child: Image.asset(
                  'assets/icon/app_icon.png',
                  width: 120,
                  height: 120,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.high,
                  semanticLabel: 'Logo Cash+',
                ),
              ),
            ),
            const SizedBox(height: 30),
            AnimatedBuilder(
              animation: titleIn,
              builder: (context, child) => Opacity(
                opacity: titleIn.value.clamp(0.0, 1.0),
                child: Transform.translate(
                  offset: Offset(0, 14 * (1 - titleIn.value)),
                  child: child,
                ),
              ),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: blockDecoration(kInk, context),
                child: const Text(
                  'Cash+',
                  style: TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1.1,
                    color: kPaper,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            AnimatedBuilder(
              animation: subIn,
              builder: (context, child) =>
                  Opacity(opacity: subIn.value.clamp(0.0, 1.0), child: child),
              child: Text(
                'Uang rapi, tanpa catat manual.',
                style: TextStyle(
                  fontSize: 13,
                  color: muted(context),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 48),
          ],
        ),
      ),
    );
  }
}
