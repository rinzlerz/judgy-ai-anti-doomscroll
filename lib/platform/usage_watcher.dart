import 'package:flutter/services.dart';

/// What is on screen right now.
class ForegroundSnapshot {
  const ForegroundSnapshot({required this.package, required this.screenOn});

  /// Package of the latest app moved to the foreground in the last 10 minutes,
  /// or null if none was seen.
  final String? package;
  final bool screenOn;

  static const unknown = ForegroundSnapshot(package: null, screenOn: false);
}

/// How habit reminders are set up on the phone.
class ReminderSettings {
  const ReminderSettings({
    required this.minutes,
    this.notificationsAllowed = true,
    this.exact = true,
  });

  /// Saved as [minutes] when reminders are off.
  static const off = -1;

  /// Minutes before each habit; 0 is at the time itself.
  final int minutes;

  /// Android shows the reminders.
  final bool notificationsAllowed;

  /// Android fires them on the minute rather than roughly.
  final bool exact;

  bool get isOn => minutes != off;
}

/// Thin wrapper around the Kotlin side in JudgyChannel.kt.
class UsageWatcher {
  UsageWatcher({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel('judgy/usage');

  final MethodChannel _channel;

  /// Whether the user granted Usage access in system settings.
  Future<bool> hasUsageAccess() async {
    try {
      return await _channel.invokeMethod<bool>('hasUsageAccess') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Opens Settings > Usage access so the user can enable Judgy.
  Future<void> openUsageAccessSettings() async {
    try {
      await _channel.invokeMethod<void>('openUsageAccessSettings');
    } on MissingPluginException {
      // Not on Android: nothing to open.
    } on PlatformException {
      // Settings screen missing on this device.
    }
  }

  Future<ForegroundSnapshot> foreground() async {
    try {
      final map =
          await _channel.invokeMapMethod<String, Object?>('getForegroundApp');
      if (map == null) return ForegroundSnapshot.unknown;
      return ForegroundSnapshot(
        package: map['package'] as String?,
        screenOn: map['screenOn'] as bool? ?? false,
      );
    } on MissingPluginException {
      return ForegroundSnapshot.unknown;
    } on PlatformException {
      return ForegroundSnapshot.unknown;
    }
  }

  /// Starts the background service so Judgy keeps watching with the app
  /// closed. Returns false if Android refused or this is not Android.
  Future<bool> startWatching() async =>
      await _call<bool>('startWatching') ?? false;

  /// Stops the background service; Judgy only watches while the app is open.
  Future<void> stopWatching() => _call<void>('stopWatching');

  /// Whether the background service is running.
  Future<bool> isWatching() async => await _call<bool>('isWatching') ?? false;

  /// Whether the user wants background watching (on unless turned off).
  Future<bool> isWatchEnabled() async =>
      await _call<bool>('isWatchEnabled') ?? false;

  /// Whether Android shows Judgy's notifications (app and channel allowed).
  Future<bool> areNotificationsAllowed() async =>
      await _call<bool>('areNotificationsAllowed') ?? false;

  /// Opens Judgy's notification settings.
  Future<void> openNotificationSettings() =>
      _call<void>('openNotificationSettings');

  /// Whether Android lets Judgy skip battery optimization (sleeps less).
  Future<bool> isIgnoringBatteryOptimizations() async =>
      await _call<bool>('isIgnoringBatteryOptimizations') ?? false;

  /// Shows Android's "let Judgy run in the background" prompt.
  Future<void> requestIgnoreBatteryOptimizations() =>
      _call<void>('requestIgnoreBatteryOptimizations');

  /// Updates the ongoing "Judgy is watching" notification.
  Future<void> updateNotification(String title, String text) =>
      _call<void>('updateNotification', args: {'title': title, 'text': text});

  /// Pops up an alert (sound, vibration) when Judgy's mood gets worse.
  /// With [lockAction] the alert gets a "Lock doom apps" button.
  Future<void> alertMood(String title, String text,
          {bool lockAction = false}) =>
      _call<void>('alertMood',
          args: {'title': title, 'text': text, 'lockAction': lockAction});

  /// Whether mood-change alerts are on (default on).
  Future<bool> loadMoodAlerts() async =>
      await _call<bool>('getMoodAlerts') ?? true;

  /// Turns mood-change alerts on or off.
  Future<void> saveMoodAlerts(bool on) =>
      _call<void>('setMoodAlerts', args: {'on': on});

  /// Whether "Display over other apps" is granted (needed to lock apps).
  Future<bool> canDrawOverlays() async =>
      await _call<bool>('canDrawOverlays') ?? false;

  /// Opens the "Display over other apps" setting for Judgy.
  Future<void> openOverlaySettings() => _call<void>('openOverlaySettings');

  /// Pulls Judgy's screen in front of a locked doom app. False if Android
  /// refused (usually the overlay permission is missing).
  Future<bool> bringToFront() async =>
      await _call<bool>('bringToFront') ?? false;

  /// Whether the doom app lock is on (saved on the phone).
  Future<bool> loadDoomLock() async =>
      await _call<bool>('getDoomLock') ?? false;

  /// Saves the doom app lock switch.
  Future<void> saveDoomLock(bool on) =>
      _call<void>('setDoomLock', args: {'on': on});

  /// Loads the mode: true is Leisure Mode, false is Productivity Mode.
  Future<bool> loadLeisureMode() async =>
      await _call<bool>('getLeisureMode') ?? false;

  /// Saves the mode.
  Future<void> saveLeisureMode(bool on) =>
      _call<void>('setLeisureMode', args: {'on': on});

  /// Pushes the latest mood, score and doom time to the home screen widget.
  /// [apps] lists the watched doom apps, one `Name=pkg1,pkg2` per line, so
  /// the widget can show today's time in each.
  Future<void> updateWidget(int mood, int meter, String doom, String apps) =>
      _call<void>('updateWidget',
          args: {'mood': mood, 'meter': meter, 'doom': doom, 'apps': apps});

  /// Calls [onLock] when the home screen widget turns the lock on, and
  /// [onLeisure] when it switches the mode (true is Leisure Mode).
  void listenForWidget({
    required void Function(bool on) onLock,
    required void Function(bool on) onLeisure,
  }) {
    try {
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'lockChanged') onLock(call.arguments == true);
        if (call.method == 'leisureChanged') onLeisure(call.arguments == true);
      });
    } catch (_) {
      // No platform side (e.g. unit tests): nothing to listen to.
    }
  }

  /// Saved mood times in seconds, keyed by mood name. Missing = default.
  Future<Map<String, int>> loadMoodSeconds() async {
    try {
      final map = await _channel.invokeMapMethod<String, int>('getMoodSeconds');
      return map ?? const {};
    } on MissingPluginException {
      return const {};
    } on PlatformException {
      return const {};
    }
  }

  /// Saves how long Judgy stays in [mood] (its enum name), in seconds.
  Future<void> saveMoodSeconds(String mood, int seconds) =>
      _call<void>('setMoodSeconds', args: {'mood': mood, 'seconds': seconds});

  /// Forgets all saved mood times (back to defaults).
  Future<void> clearMoodSeconds() => _call<void>('clearMoodSeconds');

  /// The saved weekly habits (see habits.dart), or null if none were ever
  /// saved. Unlike the rest this throws when Android can't be reached, so a
  /// failed load is never mistaken for "nothing saved".
  Future<String?> loadHabits() => _channel.invokeMethod<String>('getHabits');

  /// Saves the weekly habits. Returns whether they reached storage.
  Future<bool> saveHabits(String habits) async =>
      await _call<bool>('setHabits', args: {'habits': habits}) ?? false;

  /// The habit reminder setting, or null if Android can't be reached.
  Future<ReminderSettings?> loadReminders() async {
    final map = await _call<Map<Object?, Object?>>('getReminders');
    if (map == null) return null;
    return ReminderSettings(
      minutes: map['minutes'] as int,
      notificationsAllowed: map['notifications'] as bool,
      exact: map['exact'] as bool,
    );
  }

  /// Saves when to remind and moves the alarm. Returns whether it was saved.
  Future<bool> saveReminders(int minutes) async =>
      await _call<bool>('setReminders', args: {'minutes': minutes}) ?? false;

  /// Opens Android's "Alarms & reminders" setting for Judgy.
  Future<void> openExactAlarmSettings() =>
      _call<void>('openExactAlarmSettings');

  /// Whether a habit reminder was just tapped. True only once per tap.
  Future<bool> takeOpenHabits() async =>
      await _call<bool>('takeOpenHabits') ?? false;

  Future<T?> _call<T>(String method, {Object? args}) async {
    try {
      return await _channel.invokeMethod<T>(method, args);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}
