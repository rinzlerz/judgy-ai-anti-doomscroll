import 'package:flutter/material.dart';

import '../../platform/usage_watcher.dart';
import '../../state/habits_controller.dart';
import '../theme.dart';
import 'common.dart';

const _choices = [ReminderSettings.off, 0, 5, 15, 30, 60];

String reminderLabel(int minutes) => switch (minutes) {
      ReminderSettings.off => 'Off',
      0 => 'At the time',
      _ => '$minutes minutes before',
    };

/// Settings > Habit reminders: when to remind, for all habits.
class HabitReminderCard extends StatelessWidget {
  const HabitReminderCard({super.key, required this.habits});
  final HabitsController habits;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: habits,
      builder: (context, _) {
        final r = habits.reminders;
        return JudgyCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              ListTile(
                title: const Text('Remind me'),
                subtitle: const Text('Before each activity in the Habits tab.'),
                trailing: Text(
                  r == null ? '…' : reminderLabel(r.minutes),
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w700),
                ),
                onTap: r == null ? null : () => _choose(context, r.minutes),
              ),
              ReminderWarning(habits: habits),
            ],
          ),
        );
      },
    );
  }

  Future<void> _choose(BuildContext context, int current) async {
    final messenger = ScaffoldMessenger.of(context);
    final minutes = await showDialog<int>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Remind me'),
        children: [
          for (final m in _choices)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              title: Text(reminderLabel(m)),
              selected: m == current,
              selectedColor: JudgyColors.accent,
              trailing: m == current ? const Icon(Icons.check) : null,
              onTap: () => Navigator.of(context).pop(m),
            ),
        ],
      ),
    );
    if (minutes == null || minutes == current) return;
    if (!await habits.setReminders(minutes)) {
      messenger.showSnackBar(const SnackBar(
          content: Text('Could not save that. Please try again.')));
    }
  }
}

/// What stops reminders from working and a tap to fix it, or nothing.
class ReminderWarning extends StatelessWidget {
  const ReminderWarning({super.key, required this.habits});
  final HabitsController habits;

  @override
  Widget build(BuildContext context) {
    final r = habits.reminders;
    if (r == null || !r.isOn || (r.notificationsAllowed && r.exact)) {
      return const SizedBox.shrink();
    }
    return ListTile(
      leading: const Icon(Icons.error_outline, color: JudgyColors.coral),
      title: Text(
        r.notificationsAllowed
            ? 'Reminders may come late. Tap to allow alarms on the minute.'
            : 'Notifications are blocked, so reminders can\'t show. '
                'Tap to allow them.',
        style: const TextStyle(fontSize: 13, color: JudgyColors.coral),
      ),
      onTap: r.notificationsAllowed
          ? habits.watcher.openExactAlarmSettings
          : habits.watcher.openNotificationSettings,
    );
  }
}
