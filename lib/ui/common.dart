import 'dart:math' as math;

import 'package:flutter/material.dart';

// Neo-brutalist world: cream ground, solid colour blocks with thick black
// outlines and hard offset shadows. Important numbers and actions are printed
// on colour; everything else stays quiet so they stand out.
const kPaper = Color(0xFFF5F0E6);
const kCounter = Color(0xFFF5F0E6);
const kInk = Color(0xFF111111);
const kMuted = Color(0xFF5B574D);
const kLine = Color(0xFF111111);
const kHighlight = Color(0xFFFFD23F);
const kIncome = Color(0xFF1E8E4E);
const kDanger = Color(0xFFD7263D);

/// Deeper red for large fills that carry cream text (≥4.5:1).
const kDangerDeep = Color(0xFFC81E36);
const kSuccess = Color(0xFF2FBF71);
const kBar = Color(0xFF111111);
const kDraft = Color(0xFF4C8DFF);
// Legacy names kept so call sites in screens still compile.
const kCyan = kInk;
const kGreen = kIncome;
const kViolet = kMuted;
const kMint = kIncome;
const kAmber = Color(0xFF8A5E00);

/// Outline + hard offset shadow, the world's only depth cue.
const kBorder = 3.0;
const kShadowOffset = 5.0;

BoxDecoration blockDecoration(
  Color color,
  BuildContext context, {
  bool shadow = true,
}) => BoxDecoration(
  color: color,
  border: Border.all(color: kInk, width: kBorder),
  boxShadow: shadow
      ? [
          BoxShadow(
            color: kInk,
            offset: const Offset(kShadowOffset, kShadowOffset),
            blurRadius: 0,
          ),
        ]
      : null,
);

/// Line colour for the current theme: black on the cream ground, cream on the
/// dark ground. Coloured blocks keep their own fill in both themes and always
/// take a black outline.
Color outline(BuildContext context) => Theme.of(context).colorScheme.onSurface;

/// Text colour on the cream ground (or its dark equivalent).
Color groundText(BuildContext context) =>
    Theme.of(context).colorScheme.onSurface;

/// Block fill that reads as "plain" in the current theme.
Color paper(BuildContext context) => Theme.of(context).colorScheme.surface;

/// Secondary text on the plain ground.
Color muted(BuildContext context) =>
    Theme.of(context).colorScheme.onSurfaceVariant;

/// A solid colour block with a black outline and a hard offset shadow.
class Block extends StatelessWidget {
  const Block({
    super.key,
    required this.child,
    this.color = kPaper,
    this.padding = const EdgeInsets.all(16),
    this.shadow = true,
  });

  final Widget child;
  final Color color;
  final EdgeInsetsGeometry padding;
  final bool shadow;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: padding,
    decoration: blockDecoration(color, context),
    child: child,
  );
}

/// Success feedback: green block pinned near the top. Errors keep the theme's
/// normal bottom placement so success vs failure is instantly readable.
void showSuccessSnack(BuildContext context, String message) {
  // Measure the Scaffold that will host the bar, not the screen: inside
  // HomeShell the Scaffold is full-height but reserves its nav bar + FAB, and
  // it rejects a floating bar that would overlap them.
  final scaffold = context.findAncestorStateOfType<ScaffoldState>();
  final hostHeight =
      scaffold?.context.size?.height ?? MediaQuery.sizeOf(context).height;
  final topPad = MediaQuery.paddingOf(context).top;
  final reserved =
      (scaffold?.widget.floatingActionButton != null ? 88.0 : 0.0) +
      (scaffold?.widget.bottomNavigationBar != null ? 96.0 : 0.0);
  final lift = math.max(0.0, hostHeight - topPad - 100.0 - reserved);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: kSuccess,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.zero,
          side: const BorderSide(color: kInk, width: kBorder),
        ),
        duration: const Duration(seconds: 2),
        margin: EdgeInsets.fromLTRB(16, 0, 16, lift),
        content: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: kInk, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: kInk,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
}

/// Legacy sheet: now a bordered cream block without shadow (nested blocks
/// would fight), used where screens group a few lines together.
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 0,
    this.tint,
    this.blurred = false,
    this.blur = 0,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? tint;
  final bool blurred;
  final double blur;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: padding,
    decoration: BoxDecoration(
      color: tint ?? paper(context),
      border: Border.all(color: outline(context), width: kBorder),
    ),
    child: child,
  );
}

/// Screen ground: flat cream, edge to edge.
class ReceiptPaper extends StatelessWidget {
  const ReceiptPaper({super.key, required this.child, this.footer});

  final Widget child;
  final Widget? footer;

  @override
  Widget build(BuildContext context) =>
      ColoredBox(color: paper(context), child: child);
}

/// Divider: a solid black rule.
class ReceiptRule extends StatelessWidget {
  const ReceiptRule({
    super.key,
    this.padding = const EdgeInsets.symmetric(vertical: 12),
  });

  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: padding,
    child: Container(height: 2, color: outline(context)),
  );
}

/// One row: label and optional sub-line on the left, amount right. Expenses
/// print red with a minus, income green with a plus, so the sign never relies
/// on colour alone.
class ReceiptLine extends StatelessWidget {
  const ReceiptLine({
    super.key,
    required this.label,
    required this.amount,
    this.sub,
    this.highlight = false,
    this.income = false,
    this.negative = true,
    this.labelColor,
    this.onTap,
  });

  final String label;
  final String amount;
  final String? sub;
  final bool highlight;
  final bool income;
  final bool negative;
  final Color? labelColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final sign = income ? '+' : (negative ? '−' : '');
    final ink = highlight ? kInk : groundText(context);
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    height: 1.25,
                    color: labelColor ?? ink,
                  ),
                ),
                if (sub != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    sub!,
                    style: TextStyle(
                      fontSize: 12,
                      color: highlight ? kInk : muted(context),
                      height: 1.3,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            '$sign$amount',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: highlight
                  ? kInk
                  : (income ? kIncome : (negative ? kDanger : ink)),
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
    final boxed = highlight ? ColoredBox(color: kDraft, child: row) : row;
    return InkWell(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: outline(context), width: 2)),
        ),
        child: boxed,
      ),
    );
  }
}

/// Screen header: wordmark on a black block, optional status line beside it.
class ReceiptHead extends StatelessWidget {
  const ReceiptHead({super.key, required this.title, this.sub});

  final String title;
  final String? sub;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          color: outline(context),
          child: Text(
            title,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
              color: paper(context),
              height: 1.1,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: sub == null
              ? const SizedBox.shrink()
              : Text(
                  sub!,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: groundText(context),
                    height: 1.3,
                  ),
                ),
        ),
      ],
    ),
  );
}

/// Footer: black block with the privacy line in cream.
class ReceiptFoot extends StatelessWidget {
  const ReceiptFoot(this.caption, {super.key});

  final String caption;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    color: outline(context),
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    child: Text(
      caption,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.8,
        color: paper(context),
      ),
    ),
  );
}

/// Primary action: yellow block, black outline, hard shadow.
class GradientButton extends StatelessWidget {
  const GradientButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.height = 56,
  });

  final VoidCallback? onPressed;
  final Widget child;
  final double height;

  @override
  Widget build(BuildContext context) => Padding(
    // Room for the shadow so it is not clipped by the parent.
    padding: const EdgeInsets.only(right: kShadowOffset, bottom: kShadowOffset),
    child: SizedBox(
      width: double.infinity,
      height: height,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: kHighlight,
          foregroundColor: kInk,
          disabledBackgroundColor: paper(context),
          disabledForegroundColor: Theme.of(
            context,
          ).colorScheme.onSurfaceVariant,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
          side: const BorderSide(color: kInk, width: kBorder),
          textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
        child: child,
      ),
    ),
  );
}

/// Filter chip: cream until selected, then yellow. Always outlined.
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
  Widget build(BuildContext context) => ChoiceChip(
    label: Text(label),
    selected: selected,
    onSelected: (_) => onTap(),
    showCheckmark: false,
    labelStyle: TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w700,
      color: selected ? kInk : groundText(context),
    ),
    backgroundColor: paper(context),
    selectedColor: kHighlight,
    side: BorderSide(color: outline(context), width: 2),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
  );
}

/// Section label: black tab with cream text, like a labelled divider.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.padTop = true});

  final String text;
  final bool padTop;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: padTop ? 20 : 0, bottom: 10),
    child: Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        color: outline(context),
        child: Text(
          text.toUpperCase(),
          style: TextStyle(
            fontSize: 11,
            letterSpacing: 1.0,
            fontWeight: FontWeight.w800,
            color: paper(context),
          ),
        ),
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
    padding: const EdgeInsets.fromLTRB(24, 36, 24, 36),
    child: Column(
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: blockDecoration(kHighlight, context),
          child: Icon(icon, size: 28, color: kInk),
        ),
        const SizedBox(height: 18),
        Text(
          title,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: groundText(context),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            height: 1.45,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    ),
  );
}

/// Small outlined tag. Positive tags are yellow (myBCA source).
class SourcePill extends StatelessWidget {
  const SourcePill(this.label, {super.key, this.positive = false});

  final String label;
  final bool positive;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: positive ? kHighlight : paper(context),
      border: Border.all(color: outline(context), width: 2),
    ),
    child: Text(
      label,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w800,
        color: positive ? kInk : groundText(context),
      ),
    ),
  );
}
