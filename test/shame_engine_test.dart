import 'package:flutter_test/flutter_test.dart';
import 'package:judgy/core/doom_apps.dart';
import 'package:judgy/core/mood.dart';
import 'package:judgy/core/shame_engine.dart';

/// Feeds the engine 2-second ticks, like the controller does.
void run(ShameEngine e, Duration total, {required bool doom}) {
  const step = Duration(seconds: 2);
  var left = total;
  while (left > Duration.zero) {
    final dt = left < step ? left : step;
    e.tick(dt, inDoomApp: doom);
    left -= dt;
  }
}

void main() {
  test('starts happy at zero', () {
    final e = ShameEngine();
    expect(e.meter, 0);
    expect(e.mood, Mood.happy);
  });

  test('stays Happy for its full time (520 s by default)', () {
    final e = ShameEngine();
    run(e, const Duration(seconds: 518), doom: true);
    expect(e.mood, Mood.happy);
    run(e, const Duration(seconds: 2), doom: true);
    expect(e.meter, closeTo(20, 0.01));
    expect(e.mood, Mood.suspicious);
  });

  test('reaches Sad (60) after 22 minutes with the defaults', () {
    final e = ShameEngine();
    run(e, const Duration(minutes: 22), doom: true);
    expect(e.meter, closeTo(60, 0.01));
    expect(e.mood, Mood.sad);
  });

  test('passes through every mood in order and tops out at 100', () {
    final e = ShameEngine();
    final seen = <Mood>[e.mood];
    for (var i = 0; i < 60 * 60; i++) {
      e.tick(const Duration(seconds: 1), inDoomApp: true);
      if (seen.last != e.mood) seen.add(e.mood);
    }
    expect(seen, Mood.values);
    expect(e.meter, 100);
  });

  test('falls from 100 to 0 in 30 minutes off doom apps', () {
    final e = ShameEngine()..restore(meter: 100);
    run(e, const Duration(minutes: 15), doom: false);
    expect(e.meter, closeTo(50, 0.01));
    run(e, const Duration(minutes: 15), doom: false);
    expect(e.meter, 0);
    expect(e.mood, Mood.happy);
  });

  test(
      'custom mood times: Happy 40 s, Suspicious 20 s, Disappointed 20 s, '
      'Sad 10 s', () {
    final e = ShameEngine(
      config: const ShameConfig(
        happy: Duration(seconds: 40),
        suspicious: Duration(seconds: 20),
        disappointed: Duration(seconds: 20),
        sad: Duration(seconds: 10),
      ),
    );
    run(e, const Duration(seconds: 40), doom: true);
    expect(e.mood, Mood.suspicious);
    run(e, const Duration(seconds: 20), doom: true);
    expect(e.mood, Mood.disappointed);
    run(e, const Duration(seconds: 20), doom: true);
    expect(e.mood, Mood.sad);
    run(e, const Duration(seconds: 10), doom: true);
    expect(e.mood, Mood.done);
    run(e, const Duration(seconds: 10), doom: true);
    expect(e.meter, 100);
  });

  test('changing a mood time takes effect mid-session', () {
    final e = ShameEngine();
    run(e, const Duration(seconds: 10), doom: true);
    // 20 s for the whole Happy band: 1 point a second from here on.
    e.config = e.config.withTime(Mood.happy, const Duration(seconds: 20));
    run(e, const Duration(seconds: 19), doom: true);
    expect(e.mood, Mood.happy);
    run(e, const Duration(seconds: 2), doom: true);
    expect(e.mood, Mood.suspicious);
  });

  test('mood times are clamped to 5 s to 1 hour', () {
    const c = ShameConfig();
    expect(c.withTime(Mood.sad, Duration.zero).sad.inSeconds, 5);
    expect(c.withTime(Mood.sad, const Duration(hours: 5)).sad.inSeconds, 3600);
    expect(c.withTime(Mood.sad, const Duration(seconds: 90)).happy,
        ShameConfig.defaultHappy);
  });

  test('a short peek barely moves the meter, and it falls back', () {
    final e = ShameEngine();
    run(e, const Duration(seconds: 30), doom: true);
    expect(e.mood, Mood.happy);
    run(e, const Duration(minutes: 5), doom: false);
    expect(e.meter, 0);
  });

  test('hysteresis: stays Suspicious until 5 points below the threshold', () {
    final e = ShameEngine()..restore(meter: 21);
    expect(e.mood, Mood.suspicious);
    e.restore(meter: 16, mood: Mood.suspicious);
    expect(e.mood, Mood.suspicious);
    e.restore(meter: 14.9, mood: Mood.suspicious);
    expect(e.mood, Mood.happy);
  });

  test('demo mode runs 10x faster', () {
    final e = ShameEngine(speed: ShameEngine.demoSpeed);
    run(e, const Duration(seconds: 130), doom: true);
    expect(e.mood, Mood.disappointed);
    run(e, const Duration(seconds: 2), doom: true);
    expect(e.meter, closeTo(60, 0.01));
    expect(e.mood, Mood.sad);
  });

  test('tick reports mood changes and ignores empty ticks', () {
    final e = ShameEngine()..restore(meter: 19.99);
    expect(e.tick(Duration.zero, inDoomApp: true), isFalse);
    expect(e.tick(const Duration(seconds: 2), inDoomApp: true), isTrue);
    expect(e.mood, Mood.suspicious);
  });

  test('doom app list matches the handover defaults', () {
    expect(doomAppForPackage('com.ss.android.ugc.trill')?.name, 'TikTok');
    expect(doomAppForPackage('com.zhiliaoapp.musically')?.name, 'TikTok');
    expect(doomAppForPackage('com.android.chrome'), isNull);
    final on = {
      for (final a in kDoomApps)
        if (a.enabledByDefault) a.name
    };
    expect(on, {'TikTok', 'Instagram', 'YouTube', 'X', 'Threads'});
  });
}
