import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:judgy/platform/usage_watcher.dart';
import 'package:judgy/state/judgy_controller.dart';
import 'package:judgy/ui/screens/buddy_screen.dart';

class _Watcher extends UsageWatcher {
  final saved = <bool>[];
  @override
  Future<void> saveLeisureMode(bool on) async => saved.add(on);
}

void main() {
  late _Watcher watcher;
  late JudgyController c;

  Future<void> settle(WidgetTester t) async {
    // Judgy's face never stops moving, so pumpAndSettle would time out.
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> open(WidgetTester t, {bool leisure = false}) async {
    t.view.physicalSize = const Size(1080, 2280);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    watcher = _Watcher();
    c = JudgyController(watcher: watcher)..leisureMode = leisure;
    await t.pumpWidget(MaterialApp(
      home: ListenableBuilder(
        listenable: c,
        builder: (_, __) => BuddyScreen(controller: c),
      ),
    ));
  }

  Future<void> close(WidgetTester t) async {
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 7)); // Lets blink timers run out.
    c.dispose();
  }

  Future<void> swipe(WidgetTester t, double dx) async {
    await t.timedDrag(find.byType(PageView), Offset(dx, 0),
        const Duration(milliseconds: 400));
    await settle(t);
  }

  testWidgets('swiping left then right goes to Leisure and back', (t) async {
    await open(t);
    await swipe(t, -280);
    expect(c.leisureMode, isTrue);
    expect(find.text('ZZZ…'), findsOneWidget);
    expect(find.text('SHAME METER'), findsNothing);
    await swipe(t, 280);
    expect(c.leisureMode, isFalse);
    expect(find.text('SHAME METER'), findsOneWidget);
    expect(watcher.saved, [true, false]);
    await close(t);
  });

  testWidgets('a half swipe that springs back changes nothing', (t) async {
    await open(t);
    final g = await t.startGesture(t.getCenter(find.byType(PageView)));
    await g.moveBy(const Offset(-30, 0));
    await g.moveBy(const Offset(-220, 0));
    await t.pump(const Duration(milliseconds: 200));
    await g.moveBy(const Offset(200, 0));
    await t.pump(const Duration(milliseconds: 200));
    await g.up();
    await settle(t);
    expect(c.leisureMode, isFalse);
    expect(watcher.saved, isEmpty);
    expect(find.text('ZZZ…'), findsNothing);
    await close(t);
  });

  testWidgets('tapping the switch still works and slides the page', (t) async {
    await open(t, leisure: true);
    expect(find.text('ZZZ…'), findsOneWidget);
    await t.tap(find.text('PRODUCTIVITY'));
    await settle(t);
    expect(c.leisureMode, isFalse);
    expect(find.text('ZZZ…'), findsNothing);
    expect(watcher.saved, [false]);
    await close(t);
  });
}
