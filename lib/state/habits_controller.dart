import 'package:flutter/foundation.dart';

import '../core/habits.dart';
import '../platform/usage_watcher.dart';

enum HabitsStatus { loading, ready, failed }

/// The weekly habits, saved on the phone. Nothing can be saved until a load
/// has worked, so a failed load never overwrites what is stored.
class HabitsController extends ChangeNotifier {
  HabitsController({required this.watcher, DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final UsageWatcher watcher;
  final DateTime Function() _clock;

  HabitsStatus status = HabitsStatus.loading;
  List<Habit> _habits = const [];

  /// When to remind before each habit, or null while unknown.
  ReminderSettings? reminders;

  /// Changes run one after another, so two quick ones can't undo each other.
  Future<void> _queue = Future.value();

  /// 1 (Monday) to 7 (Sunday).
  int get today => _clock().weekday;

  /// The habits on [weekday], earliest first.
  List<Habit> on(int weekday) => habitsOn(weekday, _habits);

  Future<void> load() async {
    if (status == HabitsStatus.ready) return;
    status = HabitsStatus.loading;
    notifyListeners();
    try {
      final text = await watcher.loadHabits();
      _habits = text == null ? const [] : decodeHabits(text);
      status = HabitsStatus.ready;
    } catch (_) {
      status = HabitsStatus.failed;
    }
    await refreshReminders();
  }

  /// Re-reads the setting and permissions, e.g. back from Android's settings.
  Future<void> refreshReminders() async {
    try {
      reminders = await watcher.loadReminders();
    } catch (_) {
      reminders = null; // The week still works without the reminder card.
    }
    notifyListeners();
  }

  /// Sets when to remind for all habits ([ReminderSettings.off] for never).
  /// Returns whether it was saved.
  Future<bool> setReminders(int minutes) async {
    final saved = await watcher.saveReminders(minutes);
    await refreshReminders();
    return saved;
  }

  /// Each change returns whether it was saved; if not, nothing changes.
  Future<bool> add(Habit habit) => _change((all) => [...all, habit]);

  Future<bool> replace(Habit old, Habit habit) => _change(
      (all) => [for (final h in all) identical(h, old) ? habit : h]);

  Future<bool> remove(Habit habit) => _change((all) => [
        for (final h in all)
          if (!identical(h, habit)) h
      ]);

  Future<bool> _change(List<Habit> Function(List<Habit> all) edit) {
    final result = _queue.then((_) async {
      if (status != HabitsStatus.ready) return false;
      final next = edit(_habits);
      if (!await watcher.saveHabits(encodeHabits(next))) return false;
      _habits = next;
      notifyListeners();
      return true;
    });
    _queue = result;
    return result;
  }
}
