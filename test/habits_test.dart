import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:judgy/core/habits.dart';
import 'package:judgy/platform/usage_watcher.dart';
import 'package:judgy/state/habits_controller.dart';
import 'package:judgy/state/judgy_controller.dart';
import 'package:judgy/ui/screens/habits_screen.dart';
import 'package:judgy/ui/screens/settings_screen.dart';
import 'package:judgy/ui/theme.dart';
import 'package:judgy/ui/widgets/common.dart';

/// Stands in for the phone's storage.
class _Watcher extends UsageWatcher {
  String? stored;
  bool loadFails = false;
  bool saveFails = false;
  int saves = 0;
  ReminderSettings? reminders = const ReminderSettings(minutes: 15);
  final opened = <String>[];

  @override
  Future<ReminderSettings?> loadReminders() async => reminders;

  @override
  Future<bool> saveReminders(int minutes) async {
    if (saveFails) return false;
    reminders = ReminderSettings(minutes: minutes);
    return true;
  }

  @override
  Future<void> openNotificationSettings() async => opened.add('notifications');

  @override
  Future<void> openExactAlarmSettings() async => opened.add('exact');

  @override
  Future<String?> loadHabits() async {
    if (loadFails) throw PlatformException(code: 'broken');
    return stored;
  }

  @override
  Future<bool> saveHabits(String habits) async {
    if (saveFails) return false;
    saves++;
    stored = habits;
    return true;
  }
}

const _chest = Habit(weekday: 2, minutes: 17 * 60, name: 'Chest Day');
const _toast = Habit(weekday: 2, minutes: 20 * 60, name: 'Toastmaster');
const _laundry = Habit(weekday: 4, minutes: 19 * 60 + 30, name: 'Laundry');

void main() {
  late _Watcher watcher;
  late DateTime now;

  setUp(() {
    watcher = _Watcher();
    now = DateTime(2026, 12, 22, 9); // A Tuesday.
  });

  HabitsController controller() =>
      HabitsController(watcher: watcher, clock: () => now);
  List<String> names(HabitsController c, int day) =>
      [for (final h in c.on(day)) h.name];

  group('habits', () {
    test('time labels', () {
      String label(int h, int m) =>
          Habit(weekday: 1, minutes: h * 60 + m, name: '').timeLabel;
      expect(label(17, 0), '5pm');
      expect(label(19, 30), '7:30pm');
      expect(label(0, 5), '12:05am');
      expect(label(12, 0), '12pm');
    });

    test('a day is sorted by time, then name', () {
      const a = Habit(weekday: 2, minutes: 1200, name: 'abs');
      expect(habitsOn(2, [_toast, _laundry, a, _chest]), [_chest, a, _toast]);
    });

    test('the saved text is what HabitSchedule.kt reads', () {
      expect(encodeHabits([_chest]),
          '{"version":1,"habits":[{"day":2,"minutes":1020,"name":"Chest Day"}]}');
    });

    test('text that is not fully understood is refused', () {
      for (final bad in [
        '',
        '[]',
        '{"version":2,"habits":[]}',
        '{"version":1,"habits":[{"day":8,"minutes":0,"name":"x"}]}',
        '{"version":1,"habits":[{"day":1,"minutes":1440,"name":"x"}]}',
      ]) {
        expect(() => decodeHabits(bad), throwsFormatException, reason: bad);
      }
    });
  });

  group('saving', () {
    test('changes come back after a restart', () async {
      final c = controller();
      await c.load();
      // Not awaited one by one: quick changes must not lose each other.
      await Future.wait([c.add(_toast), c.add(_chest), c.add(_laundry)]);
      await c.remove(c.on(4).single);
      await c.replace(c.on(2).last,
          const Habit(weekday: 2, minutes: 60, name: 'Café "run"'));

      final again = controller();
      await again.load();
      expect(names(again, 2), ['Café "run"', 'Chest Day']);
      expect(names(again, 4), isEmpty);
    });

    test('a failed or unreadable load never overwrites the phone', () async {
      final saved = encodeHabits([_chest]);
      watcher
        ..stored = saved
        ..loadFails = true;
      final c = controller();
      expect(await c.add(_toast), isFalse); // Still loading.
      await c.load();
      expect(c.status, HabitsStatus.failed);
      expect(await c.add(_toast), isFalse);
      expect(watcher.stored, saved);

      watcher.loadFails = false;
      await c.load();
      expect(names(c, 2), ['Chest Day']);

      watcher.stored = 'not json';
      final broken = controller();
      await broken.load();
      expect(await broken.add(_toast), isFalse);
      expect(watcher.stored, 'not json');
      expect(watcher.saves, 0);
    });

    test('a failed save changes nothing', () async {
      final c = controller();
      await c.load();
      await c.add(_chest);
      watcher.saveFails = true;
      expect(await c.remove(c.on(2).single), isFalse);
      expect(names(c, 2), ['Chest Day']);
    });

    test('the channel tells "nothing saved" from "could not load"', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      const channel = MethodChannel('judgy/usage');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      String? stored;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getHabits') return stored;
        expect(call.method, 'setHabits');
        stored = (call.arguments as Map)['habits'] as String;
        return true;
      });
      final w = UsageWatcher();
      expect(await w.loadHabits(), isNull);
      expect(await w.saveHabits('abc'), isTrue);
      expect(await w.loadHabits(), 'abc');

      messenger.setMockMethodCallHandler(
          channel, (_) async => throw PlatformException(code: 'x'));
      await expectLater(w.loadHabits(), throwsA(isA<PlatformException>()));
      expect(await w.saveHabits('abc'), isFalse);
    });
  });

  group('screen', () {
    Future<HabitsController> open(WidgetTester t,
        [List<Habit> habits = const []]) async {
      t.view.physicalSize = const Size(1080, 2280);
      t.view.devicePixelRatio = 2.75;
      addTearDown(t.view.reset);
      if (habits.isNotEmpty) watcher.stored = encodeHabits(habits);
      final c = controller();
      addTearDown(c.dispose);
      await c.load();
      await t.pumpWidget(MaterialApp(
        theme: buildJudgyTheme(),
        builder: (_, child) => NeonGridBackground(child: child!),
        home: HabitsScreen(habits: c),
      ));
      return c;
    }

    testWidgets('today starts open and tapping a day opens it', (t) async {
      await open(t, [_toast, _chest, _laundry]);
      expect(find.text('TODAY'), findsOneWidget);
      expect(find.text('5pm'), findsOneWidget);
      expect(t.getTopLeft(find.text('Chest Day')).dy,
          lessThan(t.getTopLeft(find.text('Toastmaster')).dy));
      expect(find.text('Laundry'), findsNothing);

      await t.tap(find.text('Thursday'));
      await t.pumpAndSettle();
      expect(find.text('Laundry'), findsOneWidget);
      expect(find.text('7:30pm'), findsOneWidget);
      await t.tap(find.text('Thursday'));
      await t.pumpAndSettle();
      expect(find.text('Laundry'), findsNothing);
    });

    testWidgets('adding needs a name and a time, then shows and saves',
        (t) async {
      final c = await open(t);
      expect(find.textContaining('A free day'), findsOneWidget);
      await t.tap(find.text('Add activity'));
      await t.pumpAndSettle();
      expect(find.text('Add to Tuesday'), findsOneWidget);
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
      expect(find.text('Enter a name'), findsOneWidget);
      expect(find.text('Pick a time'), findsNWidgets(2));
      expect(watcher.saves, 0);

      await t.enterText(find.byType(TextField), '  Chest Day ');
      await t.tap(find.widgetWithIcon(OutlinedButton, Icons.schedule));
      await t.pumpAndSettle();
      await t.tap(find.text('OK')); // The picker starts at 5pm.
      await t.pumpAndSettle();
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
      expect(find.text('Chest Day'), findsOneWidget);
      expect(find.text('5pm'), findsOneWidget);
      expect(find.text('1 activity'), findsOneWidget);
      expect(names(c, 2), ['Chest Day']);
      expect(decodeHabits(watcher.stored!).single.name, 'Chest Day');
    });

    testWidgets('editing and removing', (t) async {
      await open(t, [_chest, _toast]);
      await t.tap(find.text('Chest Day'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'Leg Day');
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
      expect(find.text('Chest Day'), findsNothing);
      expect(find.text('Leg Day'), findsOneWidget);

      await t.tap(find.text('Toastmaster'));
      await t.pumpAndSettle();
      await t.tap(find.text('Remove activity'));
      await t.pumpAndSettle();
      expect(find.text('Toastmaster'), findsNothing);
      final left = decodeHabits(watcher.stored!).single;
      expect((left.name, left.minutes), ('Leg Day', 17 * 60));
    });

    testWidgets('a failed save says so and keeps the activity', (t) async {
      await open(t, [_chest]);
      watcher.saveFails = true;
      await t.tap(find.text('Chest Day'));
      await t.pumpAndSettle();
      await t.tap(find.text('Remove activity'));
      await t.pumpAndSettle();
      expect(find.textContaining('Could not save'), findsOneWidget);
      expect(find.text('Chest Day'), findsOneWidget);
    });

    testWidgets('a failed load offers a retry instead of an empty week',
        (t) async {
      watcher.loadFails = true;
      await open(t, [_chest]);
      expect(find.text('Could not load your habits.'), findsOneWidget);
      expect(find.text('Add activity'), findsNothing);
      watcher.loadFails = false;
      await t.tap(find.text('Try again'));
      await t.pumpAndSettle();
      expect(find.text('Chest Day'), findsOneWidget);
    });

    testWidgets('Settings changes when to remind', (t) async {
      final c = JudgyController(watcher: watcher);
      addTearDown(c.dispose);
      await c.habits.load();
      await t.pumpWidget(MaterialApp(
          theme: buildJudgyTheme(), home: SettingsScreen(controller: c)));
      expect(find.text('▸ HABIT REMINDERS'), findsOneWidget);
      expect(find.text('15 minutes before'), findsOneWidget);
      await t.tap(find.text('Remind me'));
      await t.pumpAndSettle();
      for (final s in ['Off', 'At the time', '60 minutes before']) {
        expect(find.text(s), findsOneWidget);
      }
      await t.tap(find.text('30 minutes before'));
      await t.pumpAndSettle();
      expect(watcher.reminders!.minutes, 30);
      expect(find.text('30 minutes before'), findsOneWidget);

      watcher.saveFails = true;
      await t.tap(find.text('Remind me'));
      await t.pumpAndSettle();
      await t.tap(find.text('Off'));
      await t.pumpAndSettle();
      expect(find.textContaining('Could not save'), findsOneWidget);
      expect(find.text('30 minutes before'), findsOneWidget);
    });

    testWidgets('says what stops reminders, unless they are off', (t) async {
      watcher.reminders = const ReminderSettings(
          minutes: 15, notificationsAllowed: false, exact: false);
      final c = await open(t);
      expect(find.textContaining('Reminders: 15 minutes before'), findsOneWidget);
      await t.tap(find.textContaining('Notifications are blocked'));
      expect(find.textContaining('may come late'), findsNothing);

      watcher.reminders = const ReminderSettings(minutes: 15, exact: false);
      await c.refreshReminders();
      await t.pump();
      await t.tap(find.textContaining('may come late'));
      expect(watcher.opened, ['notifications', 'exact']);

      watcher.reminders = const ReminderSettings(
          minutes: ReminderSettings.off, notificationsAllowed: false);
      await c.refreshReminders();
      await t.pump();
      expect(find.textContaining('Notifications are blocked'), findsNothing);
    });

    testWidgets('the new day opens after midnight', (t) async {
      final c = await open(t, [_chest]);
      now = DateTime(2026, 12, 23, 0, 1);
      await t.pumpWidget(MaterialApp(home: HabitsScreen(habits: c)));
      await t.pumpAndSettle();
      expect(find.text('Chest Day'), findsNothing);
      expect(find.textContaining('A free day'), findsOneWidget);
    });
  });
}
