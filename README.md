# Judgy

A desk buddy that judges your doomscrolling. This Flutter app (Android only) is
the brain: it watches which app is on screen, computes Judgy's mood and shows
the face. Later it sends the mood to the ESP32-S3 buddy over BLE.

## Download the APK (Android)

**[Download app-release.apk](https://github.com/rinzlerz/judgy-ai-anti-doomscroll/releases/latest/download/app-release.apk)**
(all versions are on the [Releases page](https://github.com/rinzlerz/judgy-ai-anti-doomscroll/releases))

To install it on your phone:

1. Open the link above on your Android phone. The APK downloads.
2. Tap the downloaded file. If Android asks, allow your browser or Files app
   to **install unknown apps**.
3. Tap **Install**, then open Judgy and tap **Turn on Usage access**.

The APK is signed with a development key, so Google Play Protect may show a
warning. Tap **More details > Install anyway**.

Built from *Judgy Project Handover.pdf* (Dec 9, 2026). No packages yet; they
get added phase by phase.

## Run it

1. Install Flutter (3.27 or newer) and plug in an Android phone with USB
   debugging on.
2. From this folder:
   ```
   flutter pub get
   flutter test
   flutter run
   ```
3. On first launch tap **Turn on Usage access**, find Judgy in the list and
   allow it. Back in the app, Judgy starts watching.

No phone handy? Settings > **Pretend I'm doomscrolling** drives the engine
without usage access, and **Demo mode** runs it 10× faster (Sad in about
2 minutes 12 seconds).

If Gradle complains on an older Flutter install, make a fresh project with
`flutter create --org com.judgy --platforms android judgy` and copy in `lib/`,
`test/`, `android/app/src/main/AndroidManifest.xml` and
`android/app/src/main/kotlin/com/judgy/judgy/MainActivity.kt`.

## Background watching (Phase 3)

Judgy keeps watching when the app is closed. Instead of a second Dart isolate
(`flutter_foreground_task`), the app keeps **one** Flutter engine alive for the
whole process (`JudgyEngine.kt`) and a small foreground service
(`WatchService.kt`) stops Android from killing that process. The same
`JudgyController` keeps ticking, so the screen shows live numbers the moment
you open it, and no extra packages are needed.

- It starts by itself once Usage access is on. Settings > **Keep watching when
  closed** turns it off and on.
- An ongoing notification shows the mood, e.g. "Judgy is suspicious (27%)".
- Settings > **Battery: no limits** asks Android not to put Judgy to sleep.
  On Samsung, Xiaomi and similar phones also set Judgy's battery use to
  *Unrestricted* in the app's system settings.
- If the phone sleeps, the gap counts as time off doom apps, so unlocking
  straight into TikTok doesn't bill the whole night as doomscrolling.
- Today's stats still live in memory: they survive closing the app, but not a
  reboot or Android killing the process (Phase 5 adds storage).

## Code map

| Path | What |
| --- | --- |
| `lib/core/mood.dart` | The five moods and their thresholds (20/40/60/80) |
| `lib/core/shame_engine.dart` | Pure-Dart meter: time spent in each mood (Happy 520 s, Suspicious/Disappointed/Sad 400 s each, editable in Settings > Mood timing), 100→0 in 30 min, 5-point hysteresis, demo 10× |
| `lib/core/doom_apps.dart` | Doom app list and package names (TikTok, Instagram, YouTube, X, Threads on; Facebook, Reddit off) |
| `lib/core/format.dart` | Duration formatting |
| `lib/platform/usage_watcher.dart` | Method channel `judgy/usage` to Kotlin |
| `lib/state/judgy_controller.dart` | Polls every 2 s, ticks the engine, keeps today's stats in memory, starts the background service and updates its notification |
| `lib/ui/judgy_face.dart` | `FaceParams` (eye height, lid cover, lid angle, glance, tear), 700 ms blend, random blinks, `CustomPainter` |
| `lib/ui/screens/` | Onboarding, Buddy (with mood tweak), Today, Settings |
| `android/.../JudgyChannel.kt` | UsageStatsManager foreground app (last 10 min), screen on, usage access, battery exemption, service start/stop |
| `android/.../JudgyEngine.kt` | One Flutter engine for the whole process, so the Dart brain outlives the screen |
| `android/.../WatchService.kt` | Foreground service (`specialUse`) that keeps the process alive and shows Judgy's mood in a notification |
| `android/.../BootReceiver.kt` | Turns watching back on after a reboot or app update |
| `android/.../MainActivity.kt` | The screen; borrows the engine from `JudgyEngine` |
| `test/` | 10 ShameEngine tests, 3 face tests, 5 controller tests |

## Status

| Phase | What | Status |
| --- | --- | --- |
| 0 | Project setup | Done |
| 1 | Foreground app detection | Written; needs a real phone to verify |
| 2 | ShameEngine with tests | Done, tests pass |
| 3 | Background foreground service, battery exemption | Written; needs a real phone to verify |
| 4 | Face mirror | Done |
| 5 | Data and dashboard | Partial: Today and Settings live in memory and reset on restart |
| 6 | BLE (`flutter_blue_plus`) | To do |
| 7–8 | Hardware, polish | To do |

## Next steps

1. Run on your phone and check that TikTok is detected (Buddy screen status line).
2. Leave Judgy watching for a day and check that Today adds up.
3. Persist settings (`shared_preferences`) and history (`drift`), charts with `fl_chart`.
4. Phase 6: BLE mood characteristic (meter, mood, app ID, flags) plus heartbeat.
