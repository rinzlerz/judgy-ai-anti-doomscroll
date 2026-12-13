import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../core/mood.dart';
import 'theme.dart';

/// The numbers that describe an expression. The ESP32 can use the same five
/// values to draw the OLED eyes.
@immutable
class FaceParams {
  const FaceParams({
    required this.eyeHeight,
    required this.lidCover,
    required this.lidAngle,
    required this.glance,
    required this.tear,
  });

  /// 0 (closed) to 1 (fully open).
  final double eyeHeight;

  /// How much of the eye the upper lid covers, 0 to 1.
  final double lidCover;

  /// Lid tilt, -1 to 1. Positive pulls the inner corners down (stern),
  /// negative pulls the outer corners down (sad).
  final double lidAngle;

  /// Horizontal look, -1 (left) to 1 (right). Large values turn away.
  final double glance;

  /// Tear visibility, 0 to 1.
  final double tear;

  static const happy =
      FaceParams(eyeHeight: 1, lidCover: 0, lidAngle: 0, glance: 0, tear: 0);
  static const suspicious = FaceParams(
      eyeHeight: 0.6, lidCover: 0.4, lidAngle: 0.25, glance: -0.45, tear: 0);
  static const disappointed = FaceParams(
      eyeHeight: 0.75, lidCover: 0.5, lidAngle: -0.1, glance: 0, tear: 0);
  static const sad = FaceParams(
      eyeHeight: 0.85, lidCover: 0.3, lidAngle: -0.6, glance: 0, tear: 1);
  static const done = FaceParams(
      eyeHeight: 0.4, lidCover: 0.55, lidAngle: 0, glance: 1, tear: 0);

  static FaceParams forMood(Mood m) => switch (m) {
        Mood.happy => happy,
        Mood.suspicious => suspicious,
        Mood.disappointed => disappointed,
        Mood.sad => sad,
        Mood.done => done,
      };

  static FaceParams lerp(FaceParams a, FaceParams b, double t) => FaceParams(
        eyeHeight: lerpDouble(a.eyeHeight, b.eyeHeight, t)!,
        lidCover: lerpDouble(a.lidCover, b.lidCover, t)!,
        lidAngle: lerpDouble(a.lidAngle, b.lidAngle, t)!,
        glance: lerpDouble(a.glance, b.glance, t)!,
        tear: lerpDouble(a.tear, b.tear, t)!,
      );

  @override
  bool operator ==(Object other) =>
      other is FaceParams &&
      other.eyeHeight == eyeHeight &&
      other.lidCover == lidCover &&
      other.lidAngle == lidAngle &&
      other.glance == glance &&
      other.tear == tear;

  @override
  int get hashCode => Object.hash(eyeHeight, lidCover, lidAngle, glance, tear);
}

/// Animated face: blends to the target mood over 700 ms and blinks at random.
class JudgyFace extends StatefulWidget {
  const JudgyFace(
      {super.key, required this.mood, this.size = 280, this.sleeping = false});

  final Mood mood;
  final double size;

  /// Leisure Mode: eyes shut, slow breathing glow and floating Zs.
  final bool sleeping;

  static const blendDuration = Duration(milliseconds: 700);

  /// Length of Happy's idle animation loop.
  static const idleLoop = Duration(seconds: 6);

  @override
  State<JudgyFace> createState() => _JudgyFaceState();
}

class _JudgyFaceState extends State<JudgyFace> with TickerProviderStateMixin {
  late final AnimationController _blend =
      AnimationController(vsync: this, duration: JudgyFace.blendDuration);
  late final AnimationController _blink = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 160));

  /// Slow loop that drives Happy's bounce, glow pulse, sparkles and glances.
  late final AnimationController _idle =
      AnimationController(vsync: this, duration: JudgyFace.idleLoop)..repeat();
  final _rng = math.Random();

  late FaceParams _from = FaceParams.forMood(widget.mood);
  late FaceParams _to = _from;
  late Color _glowFrom = JudgyColors.forMood(widget.mood);
  late Color _glowTo = _glowFrom;
  late double _happyFrom = widget.mood == Mood.happy ? 1 : 0;
  late double _happyTo = _happyFrom;

  @override
  void initState() {
    super.initState();
    _blend.value = 1;
    _scheduleBlink();
  }

  void _scheduleBlink() {
    Future.delayed(Duration(milliseconds: 2000 + _rng.nextInt(4000)), () {
      if (!mounted) return;
      _blink.forward(from: 0).then((_) {
        if (mounted) _blink.reverse().then((_) => _scheduleBlink());
      });
    });
  }

  @override
  void didUpdateWidget(JudgyFace old) {
    super.didUpdateWidget(old);
    if (old.mood != widget.mood) {
      final t = Curves.easeInOut.transform(_blend.value);
      _from = FaceParams.lerp(_from, _to, t);
      _glowFrom = Color.lerp(_glowFrom, _glowTo, t)!;
      _happyFrom = lerpDouble(_happyFrom, _happyTo, t)!;
      _happyTo = widget.mood == Mood.happy ? 1 : 0;
      _to = FaceParams.forMood(widget.mood);
      _glowTo = JudgyColors.forMood(widget.mood);
      _blend.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _blend.dispose();
    _blink.dispose();
    _idle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_blend, _blink, _idle]),
      builder: (context, _) {
        final size = Size(widget.size, widget.size * 0.62);
        if (widget.sleeping) {
          return CustomPaint(
              size: size, painter: SleepPainter(idle: _idle.value));
        }
        final t = Curves.easeInOut.transform(_blend.value);
        return CustomPaint(
          size: size,
          painter: FacePainter(
            params: FaceParams.lerp(_from, _to, t),
            glow: Color.lerp(_glowFrom, _glowTo, t)!,
            blink: _blink.value,
            happy: lerpDouble(_happyFrom, _happyTo, t)!,
            idle: _idle.value,
          ),
        );
      },
    );
  }
}

/// Draws a black LED-matrix screen with two glowing pixel eyes.
class FacePainter extends CustomPainter {
  FacePainter({
    required this.params,
    required this.glow,
    this.blink = 0,
    this.happy = 0,
    this.idle = 0,
  });

  final FaceParams params;
  final Color glow;

  /// 0 open, 1 fully shut.
  final double blink;

  /// How much Happy's extra life to show, 0 to 1 (blends with the mood).
  final double happy;

  /// Position in the idle loop, 0 to 1.
  final double idle;

  static const _screen = Color(0xFF020509);
  static const _tau = 2 * math.pi;

  /// Rows of "pixels" on the screen; lower means chunkier 8-bit eyes.
  static const pixelRows = 26;

  @override
  void paint(Canvas canvas, Size size) {
    final screen = RRect.fromRectAndRadius(
        Offset.zero & size, Radius.circular(size.height * 0.06));
    // Eyes glow in the mood colour, mixed with white so they read as light.
    final eyeColor = Color.lerp(glow, Colors.white, 0.35)!;

    // Mood glow around the screen, then the screen and its neon edge.
    canvas.drawRRect(
      screen.inflate(4),
      Paint()
        ..color = glow.withValues(
            alpha: 0.35 + happy * 0.2 * (0.5 + 0.5 * math.sin(_tau * idle * 2)))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22),
    );
    canvas.drawRRect(screen, Paint()..color = _screen);
    canvas.drawRRect(
      screen,
      Paint()
        ..color = glow
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    // Happy extras: a bouncy bob (3 per loop) and now and then a quick
    // playful look to one side.
    final bob = happy * math.sin(_tau * idle * 3) * size.height * 0.035;
    final peek = happy * 0.35 * math.pow(math.sin(_tau * idle), 7).toDouble();
    final p = FaceParams(
      eyeHeight: params.eyeHeight,
      lidCover: params.lidCover,
      lidAngle: params.lidAngle,
      glance: (params.glance + peek).clamp(-1.0, 1.0),
      tear: params.tear,
    );
    final open = (p.eyeHeight * (1 - blink)).clamp(0.04, 1.0);
    final turn = p.glance.abs();
    final eyeW = size.width * 0.2 * (1 - 0.35 * turn);
    final maxH = size.height * 0.5;
    final eyeH = maxH * open;
    final cy = size.height * 0.5 + bob;
    final shift = p.glance * size.width * 0.17;
    final gap = size.width * 0.15 * (1 - 0.3 * turn);

    for (final side in [-1, 1]) {
      final cx = size.width / 2 + side * (gap + eyeW / 2) + shift;
      final rect =
          Rect.fromCenter(center: Offset(cx, cy), width: eyeW, height: eyeH);
      canvas.save();
      canvas.clipRect(Offset.zero & size);
      final eye = RRect.fromRectAndRadius(rect, Radius.circular(eyeW * 0.12));
      var eyePath = Path()..addRRect(eye);
      // Happy "smiling" eyes: the eye itself is drawn as an arch (its
      // bottom curves up), so nothing dark is painted over the glow.
      if (happy > 0.01 && blink < 0.5) {
        final lift = rect.height * 0.3 * happy;
        final smile = Path()
          ..addOval(Rect.fromCenter(
            center: Offset(rect.center.dx, rect.bottom + rect.height * 0.15),
            width: rect.width * 1.6,
            height: (lift + rect.height * 0.15) * 2,
          ));
        eyePath = Path.combine(PathOperation.difference, eyePath, smile);
      }
      canvas.drawPath(
        eyePath,
        Paint()
          ..color = glow.withValues(alpha: 0.7)
          ..style = PaintingStyle.fill
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );
      canvas.drawPath(eyePath, Paint()..color = eyeColor);

      // Upper lid: a screen-coloured shape cut across the top of the eye.
      // side -1 is the left eye, whose inner corner is on its right.
      final cover = rect.top + rect.height * p.lidCover;
      final tilt = p.lidAngle * rect.height * 0.45;
      final innerY = cover + tilt;
      final outerY = cover - tilt;
      final leftY = side == -1 ? outerY : innerY;
      final rightY = side == -1 ? innerY : outerY;
      if (p.lidCover > 0.001 || p.lidAngle.abs() > 0.001) {
        final lid = Path()
          ..moveTo(rect.left - 4, rect.top - 4)
          ..lineTo(rect.right + 4, rect.top - 4)
          ..lineTo(rect.right + 4, rightY)
          ..lineTo(rect.left - 4, leftY)
          ..close();
        canvas.drawPath(lid, Paint()..color = _screen);
      }
      canvas.restore();

      // Happy sparkle: a pixel plus that twinkles above each eye.
      if (happy > 0.01) {
        final tw = math.sin(_tau * (idle * 4 + (side == 1 ? 0.5 : 0)));
        final a = (happy * tw).clamp(0.0, 1.0);
        if (a > 0.05) {
          final arm = size.height * 0.045;
          final sx =
              side == -1 ? rect.left - eyeW * 0.1 : rect.right + eyeW * 0.1;
          final sy = rect.top - arm * 1.2;
          final sp = Paint()
            ..color = Colors.white.withValues(alpha: a)
            ..strokeWidth = arm * 0.55;
          canvas.drawLine(Offset(sx - arm, sy), Offset(sx + arm, sy), sp);
          canvas.drawLine(Offset(sx, sy - arm), Offset(sx, sy + arm), sp);
        }
      }

      // Tear under the outer corner.
      if (p.tear > 0.01) {
        final tx =
            side == -1 ? rect.left + eyeW * 0.15 : rect.right - eyeW * 0.15;
        final ty = rect.bottom + size.height * 0.06;
        final r = size.height * 0.035;
        final drop = Path()
          ..moveTo(tx, ty - r * 2.2)
          ..quadraticBezierTo(tx + r * 1.2, ty - r * 0.2, tx, ty + r)
          ..quadraticBezierTo(tx - r * 1.2, ty - r * 0.2, tx, ty - r * 2.2)
          ..close();
        canvas.drawPath(
          drop,
          Paint()..color = const Color(0xFF7CC4FF).withValues(alpha: p.tear),
        );
      }
    }

    // 8-bit touch: dark gaps between "pixels" turn the eyes into blocks.
    final pitch = size.height / pixelRows;
    final gaps = Paint()
      ..color = _screen
      ..strokeWidth = pitch * 0.28;
    canvas.save();
    canvas.clipRRect(screen.deflate(2));
    for (var y = 0.0; y <= size.height; y += pitch) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gaps);
    }
    for (var x = 0.0; x <= size.width; x += pitch) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gaps);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(FacePainter old) =>
      old.params != params ||
      old.glow != glow ||
      old.blink != blink ||
      old.happy != happy ||
      old.idle != idle;
}

/// Judgy asleep (Leisure Mode): shut eyes, a slow breathing glow, and pixel
/// Zs drifting up from the corner.
class SleepPainter extends CustomPainter {
  SleepPainter({required this.idle});

  /// Position in the 6 s idle loop, 0 to 1 (one breath per loop).
  final double idle;

  static const color = Color(0xFF5A7CFF);
  static const _screen = Color(0xFF020509);
  static const _tau = 2 * math.pi;

  @override
  void paint(Canvas canvas, Size size) {
    final screen = RRect.fromRectAndRadius(
        Offset.zero & size, Radius.circular(size.height * 0.06));
    final breath = 0.5 + 0.5 * math.sin(_tau * idle);
    canvas.drawRRect(
      screen.inflate(4),
      Paint()
        ..color = color.withValues(alpha: 0.12 + 0.18 * breath)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22),
    );
    canvas.drawRRect(screen, Paint()..color = _screen);
    canvas.drawRRect(
      screen,
      Paint()
        ..color = color.withValues(alpha: 0.6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    // Shut eyes: thin lines that sag a little, like closed lids.
    final eyeW = size.width * 0.2;
    final gap = size.width * 0.15;
    final cy = size.height * 0.56 + breath * size.height * 0.015;
    final eyeColor = Color.lerp(color, Colors.white, 0.3)!
        .withValues(alpha: 0.55 + 0.35 * breath);
    final lid = Paint()
      ..color = eyeColor
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = size.height * 0.05;
    for (final side in [-1, 1]) {
      final cx = size.width / 2 + side * (gap + eyeW / 2);
      final path = Path()
        ..moveTo(cx - eyeW / 2, cy)
        ..quadraticBezierTo(cx, cy + size.height * 0.08, cx + eyeW / 2, cy);
      canvas.drawPath(path, lid);
    }

    // Three Zs, each rising and fading in turn.
    final z = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.height * 0.022;
    for (var i = 0; i < 3; i++) {
      final t = (idle * 1.5 + i / 3) % 1.0;
      final s = size.height * (0.06 + 0.05 * t);
      final x = size.width * (0.74 + 0.1 * t);
      final y = size.height * (0.42 - 0.3 * t);
      z.color = Colors.white.withValues(alpha: math.sin(math.pi * t) * 0.8);
      canvas.drawPath(
        Path()
          ..moveTo(x - s, y - s)
          ..lineTo(x + s, y - s)
          ..lineTo(x - s, y + s)
          ..lineTo(x + s, y + s),
        z,
      );
    }

    // Same LED pixel gaps as the awake face.
    final pitch = size.height / FacePainter.pixelRows;
    final gaps = Paint()
      ..color = _screen
      ..strokeWidth = pitch * 0.28;
    canvas.save();
    canvas.clipRRect(screen.deflate(2));
    for (var y = 0.0; y <= size.height; y += pitch) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gaps);
    }
    for (var x = 0.0; x <= size.width; x += pitch) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gaps);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(SleepPainter old) => old.idle != idle;
}
