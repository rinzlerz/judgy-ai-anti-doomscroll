import 'package:flutter_test/flutter_test.dart';
import 'package:judgy/core/mood.dart';
import 'package:judgy/core/shame_engine.dart';
import 'package:judgy/platform/usage_watcher.dart';
import 'package:judgy/state/judgy_controller.dart';

/// Stands in for the Kotlin side.
class FakeWatcher extends UsageWatcher {
  String? package = 'com.zhiliaoapp.musically';
  bool screenOn = true;
  bool watching = false;
  bool wanted = true;
  final List<String> notifications = [];

  @override
  Future<bool> hasUsageAccess() async => true;

  @override
  Future<ForegroundSnapshot> foreground() async =>
      ForegroundSnapshot(package: package, screenOn: screenOn);

  @override
  Future<bool> isWatchEnabled() async => wanted;

  @override
  Future<bool> startWatching() async => watching = true;

  @override
  Future<void> stopWatching() async => watching = false;

  @override
  Future<bool> isWatching() async => watching;

  @override
  Future<bool> isIgnoringBatteryOptimizations() async => false;

  @override
  Future<bool> areNotificationsAllowed() async => true;

  final Map<String, int> savedMoods = {};
  final List<String> alerts = [];
  bool alertsOn = true;

  @override
  Future<void> alertMood(String title, String text,
          {bool lockAction = false}) async =>
      alerts.add(lockAction ? 'LOCK? $title' : title);

  @override
  Future<bool> loadMoodAlerts() async => alertsOn;

  bool overlays = true;
  bool lockSaved = false;
  int broughtToFront = 0;
  int overlaySettingsOpened = 0;

  @override
  Future<bool> canDrawOverlays() async => overlays;

  @override
  Future<void> openOverlaySettings() async => overlaySettingsOpened++;

  @override
  Future<bool> bringToFront() async {
    broughtToFront++;
    return true;
  }

  @override
  Future<bool> loadDoomLock() async => lockSaved;

  @override
  Future<void> saveDoomLock(bool on) async => lockSaved = on;

  final List<String> widgetUpdates = [];
  void Function(bool)? lockListener;

  @override
  Future<void> updateWidget(
          int mood, int meter, String doom, String apps) async =>
      widgetUpdates.add('$mood|$meter|$doom|$apps');

  @override
  void listenForWidget({
    required void Function(bool on) onLock,
    required void Function(bool on) onLeisure,
  }) {
    lockListener = onLock;
    leisureListener = onLeisure;
  }

  void Function(bool on)? leisureListener;

  @override
  Future<void> saveMoodAlerts(bool on) async => alertsOn = on;

  @override
  Future<Map<String, int>> loadMoodSeconds() async => Map.of(savedMoods);

  @override
  Future<void> saveMoodSeconds(String mood, int seconds) async =>
      savedMoods[mood] = seconds;

  @override
  Future<void> clearMoodSeconds() async => savedMoods.clear();

  @override
  Future<void> updateNotification(String title, String text) async =>
      notifications.add(title);

  bool leisureSaved = false;

  @override
  Future<bool> loadLeisureMode() async => leisureSaved;

  @override
  Future<void> saveLeisureMode(bool on) async => leisureSaved = on;
}

void main() {
  late DateTime now;
  late FakeWatcher watcher;
  late JudgyController c;

  setUp(() async {
    now = DateTime(2026, 12, 10, 9);
    watcher = FakeWatcher();
    c = JudgyController(watcher: watcher, clock: () => now);
    await c.start();
    c.stop(); // Drive ticks by hand.
  });

  Future<void> advance(Duration total) async {
    const step = Duration(seconds: 2);
    var left = total;
    while (left > Duration.zero) {
      now = now.add(step);
      await c.tick();
      left -= step;
    }
  }

  test('starts the background service when usage access is granted', () {
    expect(watcher.watching, isTrue);
    expect(c.backgroundWatching, isTrue);
  });

  test('turning background watching off stops the service', () async {
    await c.setBackgroundWatching(false);
    expect(watcher.watching, isFalse);
    expect(c.backgroundWatching, isFalse);
    await c.setBackgroundWatching(true);
    expect(watcher.watching, isTrue);
  });

  test('counts doom time while ticking', () async {
    await advance(const Duration(minutes: 5));
    expect(c.today.doomTime, const Duration(minutes: 5));
    expect(c.meter, greaterThan(0));
  });

  test('a long sleep is not billed as doomscrolling', () async {
    await advance(const Duration(minutes: 1));
    // Phone sleeps for an hour, then wakes straight into TikTok.
    now = now.add(const Duration(hours: 1));
    await c.tick();
    expect(c.today.doomTime, const Duration(minutes: 1, seconds: 2));
    // Only the 2 s since waking count: a sliver of the 520 s Happy band.
    expect(c.meter, lessThan(0.1));
    expect(c.mood, Mood.happy);
  });

  test('the notification follows the mood without repeating itself', () async {
    await advance(const Duration(seconds: 2)); // Now "On TikTok."
    final before = watcher.notifications.length;
    await advance(const Duration(seconds: 10));
    // Same mood, same meter, same minute: no new notification.
    expect(watcher.notifications.length, before);
    await advance(const Duration(minutes: 10));
    expect(watcher.notifications.last, contains('suspicious'));
    expect(watcher.notifications.last, matches(RegExp(r'\(\d+%\)')));
  });

  test('mood times are saved and come back after a restart', () async {
    await c.setMoodTime(Mood.happy, 40);
    await c.setMoodTime(Mood.sad, 1); // Clamped to 5 s.
    expect(watcher.savedMoods, {'happy': 40, 'sad': 5});

    final again = JudgyController(watcher: watcher, clock: () => now);
    await again.start();
    again.stop();
    expect(again.moodTime(Mood.happy), const Duration(seconds: 40));
    expect(again.moodTime(Mood.sad), const Duration(seconds: 5));

    await again.resetMoodTimes();
    expect(again.moodTime(Mood.happy), ShameConfig.defaultHappy);
    expect(watcher.savedMoods, isEmpty);
  });

  test('Happy 40 s means Suspicious after 40 s of TikTok', () async {
    await c.setMoodTime(Mood.happy, 40);
    await advance(const Duration(seconds: 38));
    expect(c.mood, Mood.happy);
    await advance(const Duration(seconds: 2));
    expect(c.mood, Mood.suspicious);
  });

  test('alerts once each time the mood gets worse', () async {
    await c.setMoodTime(Mood.happy, 10);
    await c.setMoodTime(Mood.suspicious, 10);
    await advance(const Duration(seconds: 30));
    expect(watcher.alerts,
        ['Judgy is now suspicious', 'Judgy is now disappointed']);
    // Getting better doesn't alert.
    watcher.package = null;
    await advance(const Duration(minutes: 30));
    expect(c.mood, Mood.happy);
    expect(watcher.alerts.length, 2);
  });

  test('asks to lock the doom apps once the meter hits 100', () async {
    for (final m in [
      Mood.happy,
      Mood.suspicious,
      Mood.disappointed,
      Mood.sad
    ]) {
      await c.setMoodTime(m, 5);
    }
    await advance(const Duration(seconds: 30));
    expect(c.engine.meter, 100);
    expect(c.askLock, isTrue);
    expect(watcher.alerts.where((a) => a.startsWith('LOCK?')).length, 1);
    expect(watcher.broughtToFront, greaterThan(0));

    // "Not now": no asking again while the meter stays up there.
    c.dismissLockPrompt();
    await advance(const Duration(seconds: 30));
    expect(c.askLock, isFalse);
    expect(watcher.alerts.where((a) => a.startsWith('LOCK?')).length, 1);

    // Cool down below 90, climb back to 100: asks again.
    watcher.package = null;
    await advance(const Duration(minutes: 5));
    watcher.package = 'com.zhiliaoapp.musically';
    await advance(const Duration(seconds: 30));
    expect(c.askLock, isTrue);
    expect(await c.acceptLockPrompt(), isTrue);
    expect(c.doomLock, isTrue);
    expect(c.askLock, isFalse);
  });

  test('no lock pop-up in Leisure Mode', () async {
    for (final m in [
      Mood.happy,
      Mood.suspicious,
      Mood.disappointed,
      Mood.sad
    ]) {
      await c.setMoodTime(m, 5);
    }
    await c.setLeisureMode(true);
    await advance(const Duration(minutes: 2));
    expect(c.askLock, isFalse);
  });

  test('no alerts when switched off', () async {
    await c.setMoodAlerts(false);
    expect(watcher.alertsOn, isFalse);
    await c.setMoodTime(Mood.happy, 10);
    await advance(const Duration(seconds: 20));
    expect(c.mood, Mood.suspicious);
    expect(watcher.alerts, isEmpty);
  });

  test('worst mood starts Happy and keeps the worst one reached', () async {
    expect(c.today.worstMood, Mood.happy);
    await c.setMoodTime(Mood.happy, 10);
    await advance(const Duration(seconds: 12));
    expect(c.today.worstMood, Mood.suspicious);
    watcher.package = null;
    await advance(const Duration(minutes: 10));
    expect(c.mood, Mood.happy);
    expect(c.today.worstMood, Mood.suspicious);
  });

  test('lock: opening a doom app pulls Judgy in front and shows the lock',
      () async {
    expect(await c.setDoomLock(true), isTrue);
    expect(watcher.lockSaved, isTrue);
    await advance(const Duration(seconds: 2));
    expect(c.blockedApp?.name, 'TikTok');
    expect(watcher.broughtToFront, 1);
    c.dismissBlock();
    expect(c.blockedApp, isNull);
    // Back in TikTok: blocked again.
    await advance(const Duration(seconds: 2));
    expect(watcher.broughtToFront, 2);
    // Off doom apps: nothing happens.
    watcher.package = 'com.android.chrome';
    await advance(const Duration(seconds: 4));
    expect(watcher.broughtToFront, 2);
  });

  test('lock waits for the overlay permission, then turns on by itself',
      () async {
    watcher.overlays = false;
    expect(await c.setDoomLock(true), isFalse);
    expect(c.doomLock, isFalse);
    expect(watcher.overlaySettingsOpened, 1);
    watcher.overlays = true;
    await c.refreshAccess(); // Coming back from settings.
    expect(c.doomLock, isTrue);
    expect(watcher.lockSaved, isTrue);
  });

  test('unlocking stops blocking and is saved', () async {
    await c.setDoomLock(true);
    await advance(const Duration(seconds: 2));
    await c.setDoomLock(false);
    expect(c.blockedApp, isNull);
    expect(watcher.lockSaved, isFalse);
    await advance(const Duration(seconds: 4));
    expect(watcher.broughtToFront, 1);
  });

  test('widget gets updates only when what it shows changes', () async {
    await c.setMoodTime(Mood.happy, 400); // 0.05 points a second
    await advance(const Duration(seconds: 2));
    final n = watcher.widgetUpdates.length;
    expect(n, greaterThan(0));
    await advance(const Duration(seconds: 2)); // Same score, same minute.
    expect(watcher.widgetUpdates.length, n);
    await advance(const Duration(seconds: 20)); // Score moves to 1.
    expect(watcher.widgetUpdates.last, startsWith('0|1|'));
    expect(watcher.widgetUpdates.last, contains('TikTok='));
  });

  test('Leisure Mode stops watching: no doom time, no alerts, no lock',
      () async {
    await c.setDoomLock(true);
    await c.setLeisureMode(true);
    expect(watcher.leisureSaved, isTrue);
    expect(watcher.notifications.last, contains('Leisure Mode'));
    await advance(const Duration(minutes: 30));
    expect(c.today.doomTime, Duration.zero);
    expect(c.isDooming, isFalse);
    expect(c.currentDoomApp, isNull);
    expect(c.blockedApp, isNull);
    expect(watcher.alerts, isEmpty);
    expect(c.engine.mood, Mood.happy);

    // Back to Productivity Mode: Judgy watches TikTok again.
    await c.setLeisureMode(false);
    await advance(const Duration(seconds: 4));
    expect(c.today.doomTime, greaterThan(Duration.zero));
    expect(c.blockedApp, isNotNull);
  });

  test('switching mode from the widget switches it in the app', () async {
    await advance(const Duration(seconds: 2));
    expect(c.currentDoomApp?.name, 'TikTok');
    watcher.leisureListener!(true);
    expect(c.leisureMode, isTrue);
    expect(c.currentDoomApp, isNull);
    await advance(const Duration(seconds: 2));
    expect(watcher.notifications.last, contains('Leisure Mode'));
    watcher.leisureListener!(false);
    await advance(const Duration(seconds: 2));
    expect(c.leisureMode, isFalse);
    expect(c.currentDoomApp?.name, 'TikTok');
  });

  test('locking from the widget turns the lock on in the app', () async {
    expect(c.doomLock, isFalse);
    watcher.lockListener!(true);
    expect(c.doomLock, isTrue);
    await advance(const Duration(seconds: 2));
    expect(c.blockedApp?.name, 'TikTok');
  });
}
