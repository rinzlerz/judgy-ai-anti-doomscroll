import 'package:flutter/material.dart';

import '../theme.dart';

/// Thin glowing outlined panel used across screens.
class JudgyCard extends StatelessWidget {
  const JudgyCard({super.key, required this.child, this.padding, this.glow});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  /// Edge colour; the accent cyan by default.
  final Color? glow;

  @override
  Widget build(BuildContext context) {
    final edge = glow ?? JudgyColors.accent;
    return Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: JudgyColors.card,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: edge.withValues(alpha: 0.55)),
        boxShadow: [
          BoxShadow(color: edge.withValues(alpha: 0.18), blurRadius: 14),
        ],
      ),
      // Own transparent Material so list tiles and switches inside paint
      // their ink on the card instead of hitting Flutter's "ListTile in a
      // coloured box" assertion.
      child: Material(type: MaterialType.transparency, child: child),
    );
  }
}

/// Small uppercase label above a section, like a terminal prompt.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 22, 4, 8),
      child: Text(
        '▸ ${text.toUpperCase()}',
        style: TextStyle(
          fontSize: 12,
          letterSpacing: 2.4,
          fontWeight: FontWeight.w700,
          color: JudgyColors.accent,
          shadows: JudgyColors.glow(JudgyColors.accent, blur: 6),
        ),
      ),
    );
  }
}

/// Big glowing number with a caption, for stat tiles.
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.value,
    required this.label,
    this.color,
  });
  final String value;
  final String label;

  /// Value colour; pale ink by default.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? JudgyColors.ink;
    return JudgyCard(
      glow: color,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // One line that shrinks to fit, so long values like
          // "Done with you" always show in full.
          SizedBox(
            width: double.infinity,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value,
                  maxLines: 1,
                  style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: c,
                      shadows: JudgyColors.glow(color ?? JudgyColors.accent,
                          blur: 8))),
            ),
          ),
          const SizedBox(height: 4),
          Text(label.toUpperCase(),
              style: const TextStyle(
                  fontSize: 11, letterSpacing: 1.5, color: JudgyColors.muted)),
        ],
      ),
    );
  }
}

/// 0-100 meter drawn as chunky 8-bit blocks that light up and glow.
class MeterBar extends StatelessWidget {
  const MeterBar({
    super.key,
    required this.value,
    required this.color,
    this.blocks = 20,
  });
  final double value;
  final Color color;
  final int blocks;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 14,
      width: double.infinity,
      child: CustomPaint(
        painter: _BlockMeterPainter(
          fraction: (value / 100).clamp(0, 1).toDouble(),
          color: color,
          blocks: blocks,
        ),
      ),
    );
  }
}

class _BlockMeterPainter extends CustomPainter {
  _BlockMeterPainter({
    required this.fraction,
    required this.color,
    required this.blocks,
  });
  final double fraction;
  final Color color;
  final int blocks;

  @override
  void paint(Canvas canvas, Size size) {
    const gap = 3.0;
    final w = (size.width - gap * (blocks - 1)) / blocks;
    final lit = (fraction * blocks).ceil();
    final glow = Paint()
      ..color = color.withValues(alpha: 0.6)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    for (var i = 0; i < blocks; i++) {
      final r = Rect.fromLTWH(i * (w + gap), 0, w, size.height);
      if (i < lit && fraction > 0) {
        canvas.drawRect(r.inflate(1), glow);
        canvas.drawRect(r, Paint()..color = color);
      } else {
        canvas.drawRect(r, Paint()..color = JudgyColors.line);
      }
    }
  }

  @override
  bool shouldRepaint(_BlockMeterPainter old) =>
      old.fraction != fraction || old.color != color || old.blocks != blocks;
}

/// Plain near-black backdrop behind every screen.
class NeonGridBackground extends StatelessWidget {
  const NeonGridBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(color: JudgyColors.ground, child: child);
  }
}
