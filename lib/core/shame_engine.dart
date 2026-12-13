import 'mood.dart';

/// Tuning knobs for [ShameEngine].
class ShameConfig {
  const ShameConfig({
    this.happy = defaultHappy,
    this.suspicious = defaultSuspicious,
    this.disappointed = defaultDisappointed,
    this.sad = defaultSad,
    this.fallFromFull = const Duration(minutes: 30),
    this.hysteresis = 5,
  });

  /// Defaults keep the handover's numbers: Happy is the old 2-minute grace
  /// plus the climb to 20, so Sad still arrives after 22 minutes.
  static const defaultHappy = Duration(seconds: 520);
  static const defaultSuspicious = Duration(seconds: 400);
  static const defaultDisappointed = Duration(seconds: 400);
  static const defaultSad = Duration(seconds: 400);

  /// Allowed range for each mood's time, in seconds.
  static const minSeconds = 5;
  static const maxSeconds = 3600;

  /// Moods the user can time. "Done with you" is the last stop.
  static const timedMoods = [
    Mood.happy,
    Mood.suspicious,
    Mood.disappointed,
    Mood.sad,
  ];

  /// How long Judgy stays in each mood while you keep doomscrolling,
  /// before it moves on to the next one.
  final Duration happy;
  final Duration suspicious;
  final Duration disappointed;
  final Duration sad;

  /// Time off doom apps for the meter to fall from 100 to 0.
  final Duration fallFromFull;

  /// Points the meter must drop below a threshold before the mood steps down.
  final double hysteresis;

  /// Time spent in [mood] while scrolling. "Done" climbs to 100 at Sad's pace.
  Duration timeIn(Mood mood) => switch (mood) {
        Mood.happy => happy,
        Mood.suspicious => suspicious,
        Mood.disappointed => disappointed,
        Mood.sad || Mood.done => sad,
      };

  /// Copy with one mood's time changed, clamped to the allowed range.
  ShameConfig withTime(Mood mood, Duration time) {
    final secs = time.inSeconds.clamp(minSeconds, maxSeconds);
    final t = Duration(seconds: secs);
    return ShameConfig(
      happy: mood == Mood.happy ? t : happy,
      suspicious: mood == Mood.suspicious ? t : suspicious,
      disappointed: mood == Mood.disappointed ? t : disappointed,
      sad: mood == Mood.sad ? t : sad,
      fallFromFull: fallFromFull,
      hysteresis: hysteresis,
    );
  }

  /// Meter points gained per (scaled) second while in [mood].
  double risePerSecond(Mood mood) {
    final ms = timeIn(mood).inMilliseconds;
    return ms <= 0 ? double.infinity : _band(mood) / ms * 1000;
  }

  /// Meter points lost per (scaled) second away from doom apps.
  double get fallPerSecond => 100 / fallFromFull.inMilliseconds * 1000;

  /// Width of a mood's meter band: 20 points each (Done is 80 to 100).
  static double _band(Mood mood) {
    final next = mood.next;
    return (next == null ? 100 : next.threshold) - mood.threshold.toDouble();
  }
}

/// Pure-Dart mood logic. Feed it ticks; it tells you how judgy to be.
///
/// It knows nothing about Android, timers or Flutter, which keeps it easy to
/// unit test and lets the same numbers drive the phone face and the buddy.
class ShameEngine {
  ShameEngine({this.config = const ShameConfig(), this.speed = 1});

  /// Mood timing. Can change at any time (Settings > Mood timing).
  ShameConfig config;

  /// Time multiplier. 1 is real life; 10 is demo mode.
  double speed;

  /// Demo mode speed from the doc.
  static const double demoSpeed = 10;

  double _meter = 0;
  Mood _mood = Mood.happy;
  Duration _doomStreak = Duration.zero;

  /// 0 (angelic) to 100 (lost cause).
  double get meter => _meter;
  Mood get mood => _mood;

  /// How long the current uninterrupted doom session has lasted (real time).
  Duration get doomStreak => _doomStreak;

  /// True while doomscrolling but Judgy is still happy about it.
  bool get inGrace => _doomStreak > Duration.zero && _mood == Mood.happy;

  /// Advance the engine by [elapsed] real time.
  ///
  /// [inDoomApp] is true when the screen is on and a doom app is in front.
  /// Returns true if the mood changed.
  bool tick(Duration elapsed, {required bool inDoomApp}) {
    if (elapsed.isNegative || elapsed == Duration.zero) return false;

    if (inDoomApp) {
      _doomStreak += elapsed;
      _rise(_seconds(_scaled(elapsed)));
    } else {
      _doomStreak = Duration.zero;
      _meter -= _seconds(_scaled(elapsed)) * config.fallPerSecond;
    }
    _meter = _meter.clamp(0, 100).toDouble();
    return _updateMood();
  }

  /// Put the phone down for good: back to a happy buddy.
  void reset() {
    _meter = 0;
    _mood = Mood.happy;
    _doomStreak = Duration.zero;
  }

  /// Restore a saved state (used when the app restarts).
  void restore({required double meter, Mood? mood}) {
    _meter = meter.clamp(0, 100).toDouble();
    _mood = mood ?? Mood.happy;
    _updateMood();
  }

  /// Mood for a meter value with no history (no hysteresis).
  static Mood moodFor(double meter) {
    var m = Mood.happy;
    for (final candidate in Mood.values) {
      if (meter >= candidate.threshold) m = candidate;
    }
    return m;
  }

  bool _updateMood() {
    final old = _mood;
    // Step up while the meter has reached the next threshold.
    while (_mood.next != null && _meter >= _mood.next!.threshold) {
      _mood = _mood.next!;
    }
    // Step down only once clearly below the current threshold.
    while (_mood.previous != null &&
        _meter < _mood.threshold - config.hysteresis) {
      _mood = _mood.previous!;
    }
    return _mood != old;
  }

  /// Climbs the meter for [seconds] of scrolling, at each band's own pace.
  void _rise(double seconds) {
    var left = seconds;
    while (left > 0 && _meter < 100) {
      final band = ShameEngine.moodFor(_meter);
      final next = band.next;
      final top = next == null ? 100.0 : next.threshold.toDouble();
      final rate = config.risePerSecond(band);
      final need = (top - _meter) / rate;
      // Small tolerance so float rounding can't leave us at 19.9999.
      if (need > left + 1e-9) {
        _meter += left * rate;
        return;
      }
      _meter = top;
      left -= need;
    }
  }

  Duration _scaled(Duration d) =>
      Duration(microseconds: (d.inMicroseconds * speed).round());

  static double _seconds(Duration d) => d.inMicroseconds / 1e6;
}
