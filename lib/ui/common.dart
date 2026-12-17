import 'dart:ui' as ui;

import 'package:flutter/material.dart';

// Dark, cool palette. One family of blue-tinted neutrals, cyan primary.
const kInk = Color(0xFFF2F7FB);
const kMuted = Color(0xFF93A4B8);
const kLine = Color(0x1FFFFFFF);
const kCyan = Color(0xFF5EE1FF);
const kGreen = kCyan; // alias kept so existing call sites read the same
const kGreenSoft = Color(0x1F5EE1FF);
const kViolet = Color(0xFFA78BFA);
const kMint = Color(0xFF6EE7B7);
const kAmber = Color(0xFFF8C778);
const kDanger = Color(0xFFFF7D8A);
const kPaper = Color(0xFF05090F);

/// Deep tinted base + slow aurora glows. Fixed, sits behind every screen.
class AuroraBackground extends StatelessWidget {
  const AuroraBackground({super.key});

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: IgnorePointer(
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF08111C), Color(0xFF05090F), Color(0xFF060A12)],
              ),
            ),
            child: Stack(
              children: const [
                Positioned(top: -130, left: -110, child: _Glow(kCyan, 360, 0.22)),
                Positioned(top: 40, right: -140, child: _Glow(kViolet, 340, 0.18)),
                Positioned(bottom: -140, left: -80, child: _Glow(kMint, 340, 0.11)),
              ],
            ),
          ),
        ),
      );
}

class _Glow extends StatelessWidget {
  const _Glow(this.color, this.size, this.opacity);

  final Color color;
  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              color.withValues(alpha: opacity),
              color.withValues(alpha: opacity * 0.35),
              color.withValues(alpha: 0),
            ],
            stops: const [0, 0.45, 1],
          ),
        ),
      );
}

/// Liquid-glass panel: blurred backdrop, inner light border, tinted gradient.
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.radius = 22,
    this.tint,
    this.blurred = false,
    this.blur = 10,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? tint;
  final bool blurred;
  final double blur;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(radius);
    // Default: frosted gradient (GPU murah). Blur asli hanya dipakai kalau
    // blurred = true, dan itu pun cuma untuk satu kartu hero.
    final panel = Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: shape,
        color: Color(0xFF101A26).withValues(alpha: blurred ? 0.55 : 0.92),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: 0.09),
            (tint ?? Colors.white).withValues(alpha: 0.03),
          ],
        ),
      ),
      child: child,
    );
    return Container(
      decoration: BoxDecoration(
        borderRadius: shape,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.30),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: shape,
        child: blurred
            ? RepaintBoundary(
                child: BackdropFilter(
                  filter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
                  child: panel,
                ),
              )
            : panel,
      ),
    );
  }
}

class GradientButton extends StatefulWidget {
  const GradientButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.height = 52,
  });

  final VoidCallback? onPressed;
  final Widget child;
  final double height;

  @override
  State<GradientButton> createState() => _GradientButtonState();
}

class _GradientButtonState extends State<GradientButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    return AnimatedScale(
      scale: _pressed ? 0.98 : 1,
      duration: const Duration(milliseconds: 120),
      child: Opacity(
        opacity: enabled ? 1 : 0.45,
        child: Container(
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: const LinearGradient(colors: [kCyan, kViolet]),
            boxShadow: [
              BoxShadow(color: kCyan.withValues(alpha: 0.28), blurRadius: 24, offset: const Offset(0, 8)),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: enabled ? widget.onPressed : null,
              onHighlightChanged: (v) => setState(() => _pressed = v),
              child: Center(
                child: DefaultTextStyle(
                  style: const TextStyle(
                    color: Color(0xFF06121A),
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                  child: widget.child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class GlassChip extends StatelessWidget {
  const GlassChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(99),
        border: Border.all(
          color: selected ? kCyan.withValues(alpha: 0.55) : Colors.white.withValues(alpha: 0.12),
        ),
        gradient: LinearGradient(
          colors: selected
              ? [kCyan.withValues(alpha: 0.26), kViolet.withValues(alpha: 0.18)]
              : [Colors.white.withValues(alpha: 0.07), Colors.white.withValues(alpha: 0.03)],
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(99),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : kMuted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(
          text.toUpperCase(),
          style: const TextStyle(
            fontSize: 10.5,
            letterSpacing: 1.5,
            fontWeight: FontWeight.w700,
            color: kMuted,
          ),
        ),
      );
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: kCyan.withValues(alpha: 0.08),
                border: Border.all(color: kCyan.withValues(alpha: 0.25)),
              ),
              child: Icon(icon, size: 26, color: kCyan),
            ),
            const SizedBox(height: 16),
            Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: kInk)),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, height: 1.45, color: kMuted),
            ),
          ],
        ),
      );
}

class SourcePill extends StatelessWidget {
  const SourcePill(this.label, {super.key, this.positive = false});

  final String label;
  final bool positive;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(
          color: positive ? kCyan.withValues(alpha: 0.12) : Colors.white.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(
            color: positive ? kCyan.withValues(alpha: 0.3) : Colors.white.withValues(alpha: 0.1),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: positive ? kCyan : kMuted,
          ),
        ),
      );
}
