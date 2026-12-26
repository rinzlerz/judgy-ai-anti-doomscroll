import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../core/doom_apps.dart';
import '../core/format.dart';
import '../core/mood.dart';
import '../core/shame_engine.dart';
import '../platform/usage_watcher.dart';
import 'habits_controller.dart';

/// One point on today's mood timeline.
class MeterSample {
  const MeterSample(this.time, this.meter);
  final DateTime time;
  final double meter;
}

/// Today's numbers, kept in memory for the MVP (Phase 5 adds SQLite).
class TodayStats {
  TodayStats(this.day);

  final DateTime day;
  Duration doomTime = Duration.zero;
  Duration longestStreak = Duration.zero;
  int sessions = 0;
  double peakMeter = 0;

  /// The worst mood Judgy reached today (Happy until something happens).
  Mood worstMood = Mood.happy;
  final Map<int, Duration> perApp = {};
  final List<MeterSample> timeline = [];
}

/// The brain: every 2 seconds asks Kotlin what is on screen, ticks the
/// engine, updates today's stats and notifies the screens.
///
/// On Android it lives in a Flutter engine that outlives the screen, and a
/// foreground service keeps the process alive, so it keeps ticking with the
/// app closed (see JudgyEngine.kt and WatchService.kt).
class JudgyController extends ChangeNotifier {
  JudgyController({
    UsageWatcher? watcher,
    ShameEngine? engine,
    DateTime Function()? clock,
    this.pollInterval = const Duration(seconds: 2),
  })  : watcher = watcher ?? UsageWatcher(),
        engine = engine ?? ShameEngine(),
        _clock = clock ?? DateTime.now {
    _today = TodayStats(_dayOf(_clock()));
    habits = HabitsController(watcher: this.watcher, clock: _clock);
  }

  final UsageWatcher watcher;
  final ShameEngine engine;
  final Duration pollInterval;
  final DateTime Function() _clock;

  /// The weekly habits (Habits tab).
  late final HabitsController habits;

  Timer? _timer;
  DateTime? _lastTick;
  bool _ticking = false;

  late TodayStats _today;
  TodayStats get today => _today;

  /// A gap between ticks longer than this means the phone was asleep (or the
  /// process was paused), not that we watched the whole time.
  static const Duration maxTickGap = Duration(seconds: 15);

  bool hasUsageAccess = false;

  /// The background service is running (Judgy watches with the app closed).
  bool backgroundWatching = false;

  /// The user wants background watching (Settings switch).
  bool backgroundWanted = true;

  /// Android lets Judgy skip battery optimization.
  bool batteryUnrestricted = false;

  /// Android shows Judgy's notifications.
  bool notificationsAllowed = false;

  /// Pop up an alert when the mood gets worse (Settings switch).
  bool moodAlerts = true;

  /// Doom apps are locked: opening one pulls Judgy's lock screen in front.
  bool doomLock = false;

  /// "Display over other apps" is granted, so the lock can jump in front.
  bool canDrawOverlays = false;

  /// The locked app Judgy just blocked; the lock screen shows while set.
  DoomApp? blockedApp;

  /// Lock was pressed but the overlay permission was missing; turn the lock
  /// on as soon as the user comes back with it granted.
  bool _lockPending = false;

  String? _lastNotification;
  String? foregroundPackage;
  bool screenOn = false;
  DoomApp? currentDoomApp;

  /// Apps the user counts as doom (Settings screen).
  final Set<int> enabledDoomApps = defaultEnabledDoomAppIds();

  /// The Shame Meter hit 100: show the "lock your doom apps?" pop-up.
  bool askLock = false;

  /// Asked already for this trip to 100; asks again after the meter drops
  /// below [askLockRearm].
  bool _askedLock = false;
  static const askLockRearm = 90.0;

  /// Leisure Mode: Judgy takes a break and doesn't watch app usage (no
  /// shame, no alerts, no lock). Productivity Mode (false) watches as usual.
  bool leisureMode = false;

  /// Pretend a doom app is open; handy without usage access or on stage.
  bool simulateDoom = false;

  /// When set, the face shows this mood instead of the engine's (Buddy tweak).
  Mood? previewMood;

  bool get demoMode => engine.speed != 1;
  Mood get mood => previewMood ?? engine.mood;
  double get meter => engine.meter;
  bool get isDooming =>
      !leisureMode && (simulateDoom || currentDoomApp != null);

  Future<void> start() async {
    hasUsageAccess = await watcher.hasUsageAccess();
    backgroundWanted = await watcher.isWatchEnabled();
    await _loadMoodTimes();
    moodAlerts = await watcher.loadMoodAlerts();
    doomLock = await watcher.loadDoomLock();
    leisureMode = await watcher.loadLeisureMode();
    await habits.load();
    watcher.listenForWidget(
      onLock: (on) {
        doomLock = on;
        if (on) askLock = false;
        notifyListeners();
      },
      onLeisure: setLeisureMode,
    );
    _lastTick = _clock();
    _timer?.cancel();
    _timer = Timer.periodic(pollInterval, (_) => tick());
    await _syncBackground();
    notifyListeners();
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  /// Re-check permission, e.g. when returning from the settings screen.
  Future<void> refreshAccess() async {
    hasUsageAccess = await watcher.hasUsageAccess();
    await _syncBackground();
    notifyListeners();
  }

  Future<void> openUsageAccessSettings() => watcher.openUsageAccessSettings();

  /// Settings switch: keep watching when the app is closed.
  Future<void> setBackgroundWatching(bool on) async {
    backgroundWanted = on;
    if (!on) {
      await watcher.stopWatching();
      _lastNotification = null;
    }
    await _syncBackground();
    notifyListeners();
  }

  /// The lock button. Turning it on needs "Display over other apps"; without
  /// it the settings page opens and the lock stays off until it's granted.
  /// Returns whether the lock is on afterwards.
  Future<bool> setDoomLock(bool on) async {
    if (on) {
      canDrawOverlays = await watcher.canDrawOverlays();
      if (!canDrawOverlays) {
        _lockPending = true;
        await watcher.openOverlaySettings();
        notifyListeners();
        return false;
      }
    } else {
      blockedApp = null;
      _lockPending = false;
    }
    doomLock = on;
    if (on) askLock = false;
    notifyListeners();
    await watcher.saveDoomLock(on);
    return on;
  }

  /// Switches between Leisure Mode (on) and Productivity Mode (off).
  Future<void> setLeisureMode(bool on) async {
    leisureMode = on;
    if (on) {
      currentDoomApp = null;
      blockedApp = null;
      askLock = false;
    }
    notifyListeners();
    await watcher.saveLeisureMode(on);
    await _updateNotification();
  }

  /// Pop-up "Lock doom apps" button. Returns whether the lock is on.
  Future<bool> acceptLockPrompt() async {
    askLock = false;
    return setDoomLock(true);
  }

  /// Pop-up "Not now" button.
  void dismissLockPrompt() {
    askLock = false;
    notifyListeners();
  }

  /// Asks once each time the meter reaches 100 (Productivity Mode only).
  Future<void> _maybeAskLock() async {
    if (engine.meter < askLockRearm) _askedLock = false;
    if (_askedLock || leisureMode || doomLock || engine.meter.round() < 100) {
      return;
    }
    _askedLock = true;
    askLock = true;
    notifyListeners();
    await watcher.alertMood(
      'Shame Meter hit 100',
      'Judgy has seen enough. Lock your doom apps?',
      lockAction: true,
    );
    await watcher.bringToFront();
  }

  /// Opens the "Display over other apps" setting.
  Future<void> openOverlaySettings() => watcher.openOverlaySettings();

  /// Lock screen "OK" button: hide it (the app stays locked).
  void dismissBlock() {
    blockedApp = null;
    notifyListeners();
  }

  Future<void> _block(DoomApp app) async {
    blockedApp = app;
    notifyListeners();
    await watcher.bringToFront();
  }

  /// Settings switch: alert when the mood gets worse.
  Future<void> setMoodAlerts(bool on) async {
    moodAlerts = on;
    notifyListeners();
    await watcher.saveMoodAlerts(on);
  }

  Future<void> _alertMood() async {
    if (!moodAlerts || leisureMode) return;
    final m = engine.mood;
    final app = currentDoomApp?.name;
    final title = 'Judgy is now ${m.label.toLowerCase()}';
    final text = app == null ? m.line : '${m.line} ($app)';
    await watcher.alertMood(title, text);
  }

  /// How long Judgy stays in [mood] while you keep scrolling.
  Duration moodTime(Mood mood) => engine.config.timeIn(mood);

  /// Settings > Mood timing: set one mood's time (clamped to 5 s to 1 h).
  Future<void> setMoodTime(Mood mood, int seconds) async {
    engine.config = engine.config.withTime(mood, Duration(seconds: seconds));
    notifyListeners();
    await watcher.saveMoodSeconds(mood.name, moodTime(mood).inSeconds);
  }

  /// Settings > Mood timing > Reset.
  Future<void> resetMoodTimes() async {
    engine.config = const ShameConfig();
    notifyListeners();
    await watcher.clearMoodSeconds();
  }

  Future<void> _loadMoodTimes() async {
    final saved = await watcher.loadMoodSeconds();
    var config = engine.config;
    for (final mood in ShameConfig.timedMoods) {
      final secs = saved[mood.name];
      if (secs != null) config = config.withTime(mood, Duration(seconds: secs));
    }
    engine.config = config;
  }

  /// Opens Judgy's notification settings in Android.
  Future<void> openNotificationSettings() => watcher.openNotificationSettings();

  /// Opens Android's prompt to let Judgy run without battery limits.
  Future<void> requestBatteryExemption() =>
      watcher.requestIgnoreBatteryOptimizations();

  /// Starts the service when wanted and possible, then reads back the state.
  Future<void> _syncBackground() async {
    if (backgroundWanted && hasUsageAccess) {
      await watcher.startWatching();
    }
    backgroundWatching = await watcher.isWatching();
    batteryUnrestricted = await watcher.isIgnoringBatteryOptimizations();
    notificationsAllowed = await watcher.areNotificationsAllowed();
    canDrawOverlays = await watcher.canDrawOverlays();
    if (_lockPending && canDrawOverlays) {
      _lockPending = false;
      doomLock = true;
      await watcher.saveDoomLock(true);
    }
    if (backgroundWatching) {
      _lastNotification = null;
      await _updateNotification();
    }
  }

  String? _lastWidget;

  /// Mirrors mood, score and doom time into the home screen widget, only
  /// when something it shows has changed.
  Future<void> _updateWidget() async {
    final m = engine.mood;
    final meter = engine.meter.round();
    final doom = formatDuration(_today.doomTime);
    final apps = kDoomApps
        .where((a) => enabledDoomApps.contains(a.id))
        .map((a) => '${a.name}=${a.packages.join(',')}')
        .join('\n');
    // The minute is in the key so screen time on the widget stays fresh.
    final key = '${m.index}|$meter|$doom|$apps|${DateTime.now().minute}';
    if (key == _lastWidget) return;
    _lastWidget = key;
    await watcher.updateWidget(m.index, meter, doom, apps);
  }

  /// Mirrors the mood into the ongoing notification, only when it changes.
  Future<void> _updateNotification() async {
    if (!backgroundWatching) return;
    final m = engine.mood;
    final doom = formatDuration(_today.doomTime);
    final String title;
    final String text;
    if (leisureMode) {
      title = 'Judgy is asleep (Leisure Mode)';
      text = 'Zzz… Not watching your apps right now.';
    } else {
      title = 'Judgy is ${m.label.toLowerCase()} (${engine.meter.round()}%)';
      final now = currentDoomApp != null ? 'On ${currentDoomApp!.name}. ' : '';
      text = '$now${m.line} $doom on doom apps today.';
    }
    final key = '$title|$text';
    if (key == _lastNotification) return;
    _lastNotification = key;
    await watcher.updateNotification(title, text);
  }

  /// One poll. Public so tests can drive it without a timer.
  Future<void> tick() async {
    if (_ticking) return;
    _ticking = true;
    try {
      final snap = hasUsageAccess
          ? await watcher.foreground()
          : ForegroundSnapshot.unknown;
      final now = _clock();
      var elapsed = now.difference(_lastTick ?? now);
      _lastTick = now;

      _rollDayIfNeeded(now);

      // Woke up after a long gap (phone asleep, timer paused): we did not see
      // what happened, so count the gap as time off doom apps. Otherwise
      // unlocking straight into TikTok would bill the whole night as doom.
      if (elapsed > maxTickGap) {
        engine.tick(elapsed - pollInterval, inDoomApp: false);
        elapsed = pollInterval;
      }

      foregroundPackage = snap.package;
      screenOn = snap.screenOn;
      final app = doomAppForPackage(snap.package);
      currentDoomApp = (!leisureMode &&
              snap.screenOn &&
              app != null &&
              enabledDoomApps.contains(app.id))
          ? app
          : null;

      final wasStreak = engine.doomStreak;
      final wasMood = engine.mood;
      engine.tick(elapsed, inDoomApp: isDooming);
      _record(elapsed, wasStreak, now);
      notifyListeners();
      await _updateNotification();
      await _updateWidget();
      if (engine.mood.index > wasMood.index) await _alertMood();
      await _maybeAskLock();
      if (doomLock && currentDoomApp != null) await _block(currentDoomApp!);
    } finally {
      _ticking = false;
    }
  }

  void _record(Duration elapsed, Duration wasStreak, DateTime now) {
    final t = _today;
    if (isDooming) {
      if (wasStreak == Duration.zero) t.sessions++;
      t.doomTime += elapsed;
      final id = currentDoomApp?.id ?? 0; // 0 = simulated
      t.perApp[id] = (t.perApp[id] ?? Duration.zero) + elapsed;
      if (engine.doomStreak > t.longestStreak) {
        t.longestStreak = engine.doomStreak;
      }
    }
    t.peakMeter = math.max(t.peakMeter, engine.meter);
    if (engine.mood.index > t.worstMood.index) t.worstMood = engine.mood;
    final last = t.timeline.isEmpty ? null : t.timeline.last;
    if (last == null ||
        now.difference(last.time) >= const Duration(minutes: 1) ||
        (last.meter - engine.meter).abs() >= 2) {
      t.timeline.add(MeterSample(now, engine.meter));
    }
  }

  void _rollDayIfNeeded(DateTime now) {
    final day = _dayOf(now);
    if (day != _today.day) _today = TodayStats(day);
  }

  static DateTime _dayOf(DateTime t) => DateTime(t.year, t.month, t.day);

  void setDemoMode(bool on) {
    engine.speed = on ? ShameEngine.demoSpeed : 1;
    notifyListeners();
  }

  void setSimulateDoom(bool on) {
    simulateDoom = on;
    notifyListeners();
  }

  void setDoomAppEnabled(int id, bool on) {
    on ? enabledDoomApps.add(id) : enabledDoomApps.remove(id);
    _updateWidget();
    notifyListeners();
  }

  void setPreviewMood(Mood? m) {
    previewMood = m;
    notifyListeners();
  }

  /// "I put the phone down": forgive everything.
  void forgive() {
    engine.reset();
    notifyListeners();
  }

  @override
  void dispose() {
    stop();
    habits.dispose();
    super.dispose();
  }
}
