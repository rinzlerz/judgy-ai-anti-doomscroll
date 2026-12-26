// Opens every tab of the real app and fails on any Flutter error.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:judgy/main.dart';
import 'package:judgy/platform/usage_watcher.dart';
import 'package:judgy/state/judgy_controller.dart';

class W extends UsageWatcher {
  @override
  Future<bool> hasUsageAccess() async => true;
  @override
  Future<ForegroundSnapshot> foreground() async => const ForegroundSnapshot(
      package: 'com.zhiliaoapp.musically', screenOn: true);
  @override
  Future<bool> isWatchEnabled() async => false;
  @override
  Future<bool> isWatching() async => false;
  @override
  Future<bool> isIgnoringBatteryOptimizations() async => false;
  @override
  Future<bool> areNotificationsAllowed() async => true;
  @override
  Future<Map<String, int>> loadMoodSeconds() async => {};
  @override
  Future<bool> loadMoodAlerts() async => true;
  @override
  Future<bool> canDrawOverlays() async => true;
  @override
  Future<bool> loadDoomLock() async => false;
  @override
  Future<String?> loadHabits() async => null;
  bool tapped = false;
  @override
  Future<bool> takeOpenHabits() async {
    final t = tapped;
    tapped = false;
    return t;
  }
  @override
  void listenForWidget({
    required void Function(bool on) onLock,
    required void Function(bool on) onLeisure,
  }) {}
}

void main() {
  testWidgets('a tapped reminder opens the Habits tab', (t) async {
    final w = W()..tapped = true;
    final c = JudgyController(watcher: w);
    await t.runAsync(() => c.start());
    c.stop();
    Finder title(String s) =>
        find.descendant(of: find.byType(AppBar), matching: find.text(s));
    // Judgy was not running: the tap is waiting when the screen opens.
    await t.pumpWidget(JudgyApp(controller: c));
    await t.pump(const Duration(seconds: 1));
    expect(title('Habits'), findsOneWidget);
    // Judgy was open on another tab, then came back through a reminder.
    await t.tap(find.text('Settings').last);
    await t.pump(const Duration(seconds: 1));
    expect(title('Settings'), findsOneWidget);
    w.tapped = true;
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump(const Duration(seconds: 1));
    await t.pump();
    expect(title('Habits'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 7));
  });

  testWidgets('smoke', (t) async {
    t.view.physicalSize = const Size(1080, 2280);
    t.view.devicePixelRatio = 2.75;
    final c = JudgyController(watcher: W());
    await t.runAsync(() => c.start());
    c.stop();
    final base = DateTime.now();
    for (var i = 0; i < 5; i++) {
      c.today.timeline
          .add(MeterSample(base.add(Duration(minutes: i)), i * 20.0));
    }
    await t.pumpWidget(JudgyApp(controller: c));
    await t.pump(const Duration(seconds: 2));
    for (final tab in ['Today', 'Habits', 'Settings', 'Buddy']) {
      await t.tap(find.text(tab).last);
      await t.pump(const Duration(seconds: 1));
      expect(t.takeException(), isNull, reason: tab);
    }
    await t.tap(find.text('Settings').last);
    await t.pump(const Duration(seconds: 1));
    await t.scrollUntilVisible(find.text('Preview a mood'), 200);
    await t.tap(find.text('Preview a mood'));
    await t.pump(const Duration(seconds: 1));
    c.setPreviewMood(c.engine.mood);
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('Buddy').last);
    await t.pump(const Duration(seconds: 3));
    expect(t.takeException(), isNull);
    expect(t.takeException(), isNull);
    // Lock doom apps, then "open TikTok": the lock screen takes over.
    await t.runAsync(() => c.setDoomLock(true));
    await t.runAsync(c.tick);
    await t.pump(const Duration(seconds: 1));
    expect(find.text('TIKTOK IS LOCKED'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.tap(find.text("OK, I'LL PUT IT DOWN"));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('DOOM APPS LOCKED'), findsOneWidget);
    expect(t.takeException(), isNull);
    // Shame Meter at 100: the lock pop-up shows over the app.
    c.askLock = true;
    c.dismissBlock();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('SHAME METER HIT 100'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.tap(find.text('Not now'));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('SHAME METER HIT 100'), findsNothing);
    // Leisure Mode: only sleeping Judgy and the mode switch.
    await t.runAsync(() => c.setDoomLock(false));
    await t.tap(find.text('LEISURE'));
    await t.pump(); // Starts the slide to the Leisure page.
    await t.pump(const Duration(seconds: 2));
    await t.pump();
    expect(c.leisureMode, isTrue);
    expect(find.text('ZZZ…'), findsOneWidget);
    expect(find.text('LOCK DOOM APPS'), findsNothing);
    expect(find.text('SHAME METER'), findsNothing);
    expect(t.takeException(), isNull);
    await t.tap(find.text('PRODUCTIVITY'));
    await t.pump();
    await t.pump(const Duration(seconds: 2));
    await t.pump();
    expect(find.text('SHAME METER'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 7));
  });
}
