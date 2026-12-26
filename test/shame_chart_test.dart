import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:judgy/state/judgy_controller.dart';
import 'package:judgy/ui/widgets/shame_chart.dart';

void main() {
  final nine = DateTime(2026, 12, 22, 9);
  final samples = [
    for (var i = 0; i <= 240; i++)
      MeterSample(nine.add(Duration(minutes: i)), (i % 100).toDouble()),
  ];
  final full = ChartWindow(samples.first.time, samples.last.time);

  test('window stays inside the day and stops at one minute', () {
    final left = ChartWindow.around(full, nine, 0.5, const Duration(hours: 1))!;
    expect(left.label, '09:00 – 10:00');
    final right =
        ChartWindow.around(full, full.end, 0.5, const Duration(hours: 1))!;
    expect(right.label, '12:00 – 13:00');
    expect(ChartWindow.around(full, nine, 0, Duration.zero)!.span,
        ChartWindow.minSpan);
    expect(ChartWindow.around(full, nine, 0, const Duration(days: 1)), isNull);
  });

  test('ticks are round clock times', () {
    final w = ChartWindow(
        DateTime(2026, 12, 22, 9, 7), DateTime(2026, 12, 22, 9, 43));
    expect(w.ticks().map(w.clock), ['09:10', '09:20', '09:30', '09:40']);
  });

  Future<ScrollController> pump(WidgetTester t) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ListView(controller: scroll, children: [
          ShameChart(samples: samples),
          const SizedBox(height: 2000),
        ]),
      ),
    ));
    return scroll;
  }

  Finder plot() => find
      .descendant(
          of: find.byType(LayoutBuilder), matching: find.byType(CustomPaint))
      .first;

  testWidgets('buttons zoom in, out and back to the whole day', (t) async {
    await pump(t);
    expect(find.text('09:00 – 13:00'), findsOneWidget);
    await t.tap(find.byTooltip('Zoom in'));
    await t.pump();
    expect(find.text('10:00 – 12:00'), findsOneWidget);
    await t.tap(find.byTooltip('Zoom in'));
    await t.pump();
    expect(find.text('10:30 – 11:30'), findsOneWidget);
    await t.tap(find.byTooltip('Zoom out'));
    await t.pump();
    expect(find.text('10:00 – 12:00'), findsOneWidget);
    await t.tap(find.byTooltip('Show whole day'));
    await t.pump();
    expect(find.text('09:00 – 13:00'), findsOneWidget);
  });

  testWidgets('a vertical pinch zooms instead of scrolling the page',
      (t) async {
    final scroll = await pump(t);
    final c = t.getCenter(plot());
    final a = await t.startGesture(c - const Offset(0, 20), pointer: 1);
    final b = await t.startGesture(c + const Offset(0, 20), pointer: 2);
    for (var i = 0; i < 6; i++) {
      await a.moveBy(const Offset(0, -10));
      await b.moveBy(const Offset(0, 10));
      await t.pump();
    }
    await a.up();
    await b.up();
    await t.pump();
    expect(find.text('09:00 – 13:00'), findsNothing);
    expect(scroll.offset, 0);
    expect(t.takeException(), isNull);
  });

  testWidgets('one finger: sideways moves the chart, up scrolls the page',
      (t) async {
    final scroll = await pump(t);
    await t.tap(find.byTooltip('Zoom in'));
    await t.pump();
    await t.timedDrag(
        plot(), const Offset(-200, 0), const Duration(milliseconds: 300));
    await t.pump();
    expect(find.text('10:00 – 12:00'), findsNothing);
    expect(scroll.offset, 0);
    await t.drag(plot(), const Offset(0, -80));
    await t.pump();
    expect(scroll.offset, greaterThan(0));
  });
}
