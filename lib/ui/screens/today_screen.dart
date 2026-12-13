import 'package:flutter/material.dart';

import '../../core/doom_apps.dart';
import '../../core/format.dart';
import '../../core/shame_engine.dart';
import '../../state/judgy_controller.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Today's doomscrolling numbers. In memory for now; Phase 5 adds SQLite
/// and fl_chart.
class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key, required this.controller});
  final JudgyController controller;

  @override
  Widget build(BuildContext context) {
    final t = controller.today;
    final apps = t.perApp.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final maxApp = apps.isEmpty ? Duration.zero : apps.first.value;

    return Scaffold(
      appBar: AppBar(title: const Text('Today')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          IntrinsicHeight(
              child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                  child: StatTile(
                      value: formatDuration(t.doomTime), label: 'Doom time')),
              const SizedBox(width: 12),
              Expanded(
                  child:
                      StatTile(value: '${t.sessions}', label: 'Doom sessions')),
            ],
          )),
          const SizedBox(height: 12),
          IntrinsicHeight(
              child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                  child: StatTile(
                      value: formatDuration(t.longestStreak),
                      label: 'Longest streak')),
              const SizedBox(width: 12),
              Expanded(
                  child: StatTile(
                      value: t.worstMood.label,
                      label: 'Worst mood',
                      color: JudgyColors.forMood(t.worstMood))),
            ],
          )),
          const SectionLabel('Shame meter today'),
          JudgyCard(
            child: t.timeline.length < 2
                ? const SizedBox(
                    height: 140,
                    child: Center(
                        child: Text('Not much to show yet.',
                            style: TextStyle(color: JudgyColors.muted))))
                : Column(
                    children: [
                      SizedBox(
                        height: 190,
                        child: Row(
                          children: [
                            const RotatedBox(
                              quarterTurns: 3,
                              child: Text('SHAME SCORE (0-100)',
                                  style: _axisTitle),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: CustomPaint(
                                size: Size.infinite,
                                painter: _TimelinePainter(t.timeline),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text('TIME OF DAY', style: _axisTitle),
                    ],
                  ),
          ),
          const SectionLabel('By app'),
          JudgyCard(
            child: apps.isEmpty
                ? const Text('No doom apps today. Judgy is proud.',
                    style: TextStyle(color: JudgyColors.muted))
                : Column(
                    children: [
                      for (final e in apps)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              SizedBox(
                                  width: 90,
                                  child: Text(_appName(e.key),
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w600))),
                              Expanded(
                                child: MeterBar(
                                  value: maxApp == Duration.zero
                                      ? 0
                                      : 100 *
                                          e.value.inMilliseconds /
                                          maxApp.inMilliseconds,
                                  color: JudgyColors.coral,
                                ),
                              ),
                              const SizedBox(width: 12),
                              SizedBox(
                                width: 56,
                                child: Text(formatDuration(e.value),
                                    textAlign: TextAlign.right),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  static String _appName(int id) {
    if (id == 0) return 'Simulated';
    return kDoomApps.firstWhere((a) => a.id == id).name;
  }
}

const _axisTitle = TextStyle(
  fontSize: 10,
  letterSpacing: 1.5,
  fontWeight: FontWeight.w700,
  color: JudgyColors.accent,
);

/// Shame score (y, 0-100) over today's time (x), with mood bands marked.
class _TimelinePainter extends CustomPainter {
  _TimelinePainter(this.samples);
  final List<MeterSample> samples;

  /// Room for the y tick numbers (left) and the time labels (bottom).
  static const _left = 26.0;
  static const _bottom = 18.0;

  @override
  void paint(Canvas canvas, Size size) {
    final start = samples.first.time;
    final end = samples.last.time;
    final span = end.difference(start).inMilliseconds;
    if (span <= 0) return;

    final plot = Rect.fromLTRB(_left, 6, size.width, size.height - _bottom);
    double yFor(double v) => plot.bottom - plot.height * v / 100;
    double xFor(DateTime t) =>
        plot.left + plot.width * t.difference(start).inMilliseconds / span;

    // Y axis: score ticks, with the mood each line starts.
    final guide = Paint()
      ..color = JudgyColors.line
      ..strokeWidth = 1;
    for (var v = 0; v <= 100; v += 20) {
      final y = yFor(v.toDouble());
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), guide);
      _text(canvas, '$v', Offset(plot.left - 4, y),
          color: JudgyColors.muted, alignRight: true);
      final mood = v < 100 ? ShameEngine.moodFor(v.toDouble()) : null;
      if (mood != null && v > 0) {
        _text(canvas, mood.label, Offset(plot.right - 2, y - 7),
            color: JudgyColors.forMood(mood).withValues(alpha: 0.8),
            alignRight: true,
            size: 8);
      }
    }

    // Axis lines.
    final axis = Paint()
      ..color = JudgyColors.accent.withValues(alpha: 0.7)
      ..strokeWidth = 1.2;
    canvas.drawLine(plot.bottomLeft, plot.topLeft, axis);
    canvas.drawLine(plot.bottomLeft, plot.bottomRight, axis);

    // X axis: start, middle and end times.
    final withSeconds = span < const Duration(minutes: 3).inMilliseconds;
    for (final f in [0.0, 0.5, 1.0]) {
      final t = start.add(Duration(milliseconds: (span * f).round()));
      final x = xFor(t);
      canvas.drawLine(Offset(x, plot.bottom), Offset(x, plot.bottom + 3), axis);
      _text(canvas, _clock(t, withSeconds), Offset(x, plot.bottom + 10),
          color: JudgyColors.muted, center: true, alignRight: f == 1.0);
    }

    final path = Path();
    for (var i = 0; i < samples.length; i++) {
      final s = samples[i];
      final x = xFor(s.time);
      final y = yFor(s.meter);
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = JudgyColors.coral.withValues(alpha: 0.6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = JudgyColors.coral
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round,
    );
  }

  static String _clock(DateTime t, bool seconds) {
    String two(int n) => n.toString().padLeft(2, '0');
    final hm = '${two(t.hour)}:${two(t.minute)}';
    return seconds ? '$hm:${two(t.second)}' : hm;
  }

  /// Draws a small label. [at] is its right edge when [alignRight], its
  /// centre when [center] (the last x label hugs the right edge instead),
  /// and is vertically centred either way.
  static void _text(
    Canvas canvas,
    String text,
    Offset at, {
    required Color color,
    bool alignRight = false,
    bool center = false,
    double size = 9,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(fontFamily: kJudgyFont, fontSize: size, color: color),
      ),
    )
      // Set through the setter: some editors' analyzers don't see the
      // constructor's textDirection parameter in newer Flutter versions.
      ..textDirection = TextDirection.ltr
      ..layout();
    final dx = center && !alignRight
        ? at.dx - tp.width / 2
        : (alignRight ? at.dx - tp.width : at.dx);
    // The first x label starts at the axis instead of hanging off the left.
    final x = center && !alignRight ? dx.clamp(_left - 4, double.infinity) : dx;
    tp.paint(canvas, Offset(x.toDouble(), at.dy - tp.height / 2));
  }

  @override
  bool shouldRepaint(_TimelinePainter old) => true;
}
