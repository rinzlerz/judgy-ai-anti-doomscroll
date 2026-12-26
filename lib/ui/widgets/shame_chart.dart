import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../core/shame_engine.dart';
import '../../state/judgy_controller.dart';
import '../theme.dart';

/// The part of the day the chart shows.
class ChartWindow {
  const ChartWindow(this.start, this.end);
  final DateTime start;
  final DateTime end;

  Duration get span => end.difference(start);

  /// The closest you can zoom in.
  static const minSpan = Duration(minutes: 1);

  /// A window of [span] with [anchor] sitting at [fraction] (0 left, 1 right)
  /// of its width, kept inside [full]. Null means everything is in view.
  static ChartWindow? around(
    ChartWindow full,
    DateTime anchor,
    double fraction,
    Duration span,
  ) {
    if (span < minSpan) span = minSpan;
    if (span >= full.span) return null;
    var start = anchor.subtract(span * fraction);
    final latest = full.end.subtract(span);
    if (start.isAfter(latest)) start = latest;
    if (start.isBefore(full.start)) start = full.start;
    return ChartWindow(start, start.add(span));
  }

  DateTime at(double fraction) => start.add(span * fraction);

  /// Round clock times inside the window for the x axis, at most five.
  List<DateTime> ticks() {
    final step = _steps.firstWhere((s) => span <= s * 4,
        orElse: () => const Duration(hours: 6));
    final midnight = DateTime(start.year, start.month, start.day);
    final first =
        (start.difference(midnight).inMicroseconds / step.inMicroseconds)
            .ceil();
    return [
      for (var t = midnight.add(step * first); !t.isAfter(end); t = t.add(step))
        t,
    ];
  }

  static const _steps = [
    Duration(seconds: 1),
    Duration(seconds: 5),
    Duration(seconds: 15),
    Duration(seconds: 30),
    Duration(minutes: 1),
    Duration(minutes: 2),
    Duration(minutes: 5),
    Duration(minutes: 10),
    Duration(minutes: 15),
    Duration(minutes: 30),
    Duration(hours: 1),
    Duration(hours: 2),
    Duration(hours: 3),
    Duration(hours: 6),
  ];

  /// "14:05", or "14:05:30" when zoomed in close.
  String clock(DateTime t) {
    String two(int n) => n.toString().padLeft(2, '0');
    final hm = '${two(t.hour)}:${two(t.minute)}';
    return span < const Duration(minutes: 4) ? '$hm:${two(t.second)}' : hm;
  }

  String get label => '${clock(start)} – ${clock(end)}';
}

/// Shame score over today's time. Pinch (or use the buttons) to zoom in on
/// a time, drag sideways to move, reset to see the whole day again.
class ShameChart extends StatefulWidget {
  const ShameChart({super.key, required this.samples});

  /// At least two samples, oldest first.
  final List<MeterSample> samples;

  @override
  State<ShameChart> createState() => _ShameChartState();
}

class _ShameChartState extends State<ShameChart> {
  /// Null while the whole day is in view, so it keeps growing live.
  ChartWindow? _zoom;

  // Where the current gesture began.
  Duration _gestureSpan = Duration.zero;
  DateTime _gestureAnchor = DateTime(0);

  ChartWindow get _full =>
      ChartWindow(widget.samples.first.time, widget.samples.last.time);

  /// The zoomed window, unless a new day started and it no longer exists.
  ChartWindow get _view {
    final z = _zoom;
    final full = _full;
    if (z == null || z.start.isBefore(full.start) || z.end.isAfter(full.end)) {
      return full;
    }
    return z;
  }

  void _zoomBy(double factor) {
    final view = _view;
    setState(() => _zoom =
        ChartWindow.around(_full, view.at(0.5), 0.5, view.span * (1 / factor)));
  }

  double _fraction(double dx, double width) =>
      ((dx - _TimelinePainter.left) / (width - _TimelinePainter.left))
          .clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final view = _view;
    final zoomed = view.span < _full.span;
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(view.label,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w700)),
              ),
            ),
            IconButton(
              tooltip: 'Zoom out',
              icon: const Icon(Icons.zoom_out),
              onPressed: zoomed ? () => _zoomBy(0.5) : null,
            ),
            IconButton(
              tooltip: 'Zoom in',
              icon: const Icon(Icons.zoom_in),
              onPressed:
                  view.span > ChartWindow.minSpan ? () => _zoomBy(2) : null,
            ),
            IconButton(
              tooltip: 'Show whole day',
              icon: const Icon(Icons.zoom_out_map),
              onPressed: zoomed ? () => setState(() => _zoom = null) : null,
            ),
          ],
        ),
        SizedBox(
          height: 190,
          child: Row(
            children: [
              const RotatedBox(
                quarterTurns: 3,
                child: Text('SHAME SCORE (0-100)', style: _axisTitle),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) => RawGestureDetector(
                    behavior: HitTestBehavior.opaque,
                    gestures: {
                      _PinchRecognizer: GestureRecognizerFactoryWithHandlers<
                          _PinchRecognizer>(
                        _PinchRecognizer.new,
                        (r) => r
                          ..onStart = (d) {
                            final v = _view;
                            _gestureSpan = v.span;
                            _gestureAnchor = v.at(
                                _fraction(d.localFocalPoint.dx, box.maxWidth));
                          }
                          ..onUpdate = (d) {
                            if (d.scale <= 0) return;
                            setState(() => _zoom = ChartWindow.around(
                                  _full,
                                  _gestureAnchor,
                                  _fraction(d.localFocalPoint.dx, box.maxWidth),
                                  _gestureSpan * (1 / d.scale),
                                ));
                          },
                      ),
                    },
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: _TimelinePainter(widget.samples, view),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        const Text('TIME OF DAY', style: _axisTitle),
        const SizedBox(height: 4),
        const Text('Pinch to zoom, drag sideways to move.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11, color: JudgyColors.muted)),
      ],
    );
  }
}

/// Takes the gesture as soon as a second finger lands, so the page's own
/// vertical scrolling can't steal a pinch. One finger up or down still
/// scrolls the page.
class _PinchRecognizer extends ScaleGestureRecognizer {
  @override
  void handleEvent(PointerEvent event) {
    super.handleEvent(event);
    if (event is PointerDownEvent && pointerCount >= 2) {
      resolve(GestureDisposition.accepted);
    }
  }
}

const _axisTitle = TextStyle(
  fontSize: 10,
  letterSpacing: 1.5,
  fontWeight: FontWeight.w700,
  color: JudgyColors.accent,
);

/// Shame score (y, 0-100) over [view] (x), with mood bands marked.
class _TimelinePainter extends CustomPainter {
  _TimelinePainter(this.samples, this.view);
  final List<MeterSample> samples;
  final ChartWindow view;

  /// Room for the y tick numbers (left) and the time labels (bottom).
  static const left = 26.0;
  static const _bottom = 18.0;

  @override
  void paint(Canvas canvas, Size size) {
    final span = view.span.inMilliseconds;
    if (span <= 0) return;

    final plot = Rect.fromLTRB(left, 6, size.width, size.height - _bottom);
    double yFor(double v) => plot.bottom - plot.height * v / 100;
    double xFor(DateTime t) =>
        plot.left + plot.width * t.difference(view.start).inMilliseconds / span;

    // Y axis: score ticks, with the mood each line starts.
    final guide = Paint()
      ..color = JudgyColors.line
      ..strokeWidth = 1;
    for (var v = 0; v <= 100; v += 20) {
      final y = yFor(v.toDouble());
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), guide);
      _text(canvas, '$v', Offset(plot.left - 4, y), size,
          color: JudgyColors.muted, alignRight: true);
      final mood = v < 100 ? ShameEngine.moodFor(v.toDouble()) : null;
      if (mood != null && v > 0) {
        _text(canvas, mood.label, Offset(plot.right - 2, y - 7), size,
            color: JudgyColors.forMood(mood).withValues(alpha: 0.8),
            alignRight: true,
            fontSize: 8);
      }
    }

    // Axis lines.
    final axis = Paint()
      ..color = JudgyColors.accent.withValues(alpha: 0.7)
      ..strokeWidth = 1.2;
    canvas.drawLine(plot.bottomLeft, plot.topLeft, axis);
    canvas.drawLine(plot.bottomLeft, plot.bottomRight, axis);

    // X axis: round clock times, with a faint line up to the graph.
    for (final t in view.ticks()) {
      final x = xFor(t);
      canvas.drawLine(Offset(x, plot.top), Offset(x, plot.bottom), guide);
      canvas.drawLine(Offset(x, plot.bottom), Offset(x, plot.bottom + 3), axis);
      _text(canvas, view.clock(t), Offset(x, plot.bottom + 10), size,
          color: JudgyColors.muted);
    }

    final path = Path();
    for (var i = 0; i < samples.length; i++) {
      final s = samples[i];
      final x = xFor(s.time);
      final y = yFor(s.meter);
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    // Zoomed in, the line runs on past both sides of the plot.
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(plot.left, 0, plot.right, plot.bottom + 4));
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
    canvas.restore();
  }

  /// Draws a small label, vertically centred on [at]. [at] is its right edge
  /// when [alignRight], else its centre, nudged to stay on the canvas.
  static void _text(
    Canvas canvas,
    String text,
    Offset at,
    Size canvasSize, {
    required Color color,
    bool alignRight = false,
    double fontSize = 9,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style:
            TextStyle(fontFamily: kJudgyFont, fontSize: fontSize, color: color),
      ),
    )
      // Set through the setter: some editors' analyzers don't see the
      // constructor's textDirection parameter in newer Flutter versions.
      ..textDirection = TextDirection.ltr
      ..layout();
    var x = alignRight ? at.dx - tp.width : at.dx - tp.width / 2;
    if (x + tp.width > canvasSize.width) x = canvasSize.width - tp.width;
    if (x < 0) x = 0;
    tp.paint(canvas, Offset(x, at.dy - tp.height / 2));
  }

  @override
  bool shouldRepaint(_TimelinePainter old) => true;
}
