import 'package:flutter/material.dart';

import '../../core/habits.dart';
import '../../state/habits_controller.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/habit_reminders.dart';

/// Monday to Sunday as cards that open to show that day's activities. They
/// repeat every week; today is highlighted and starts open.
class HabitsScreen extends StatelessWidget {
  const HabitsScreen({super.key, required this.habits});
  final HabitsController habits;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Habits')),
      body: ListenableBuilder(
        listenable: habits,
        builder: (context, _) => switch (habits.status) {
          HabitsStatus.loading =>
            const Center(child: CircularProgressIndicator()),
          HabitsStatus.failed => _LoadFailed(onRetry: habits.load),
          HabitsStatus.ready => _week(context),
        },
      ),
    );
  }

  Widget _week(BuildContext context) {
    final today = habits.today;
    // Not a lazy list: a day scrolled out of view must stay open.
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Your week, on repeat. Tap a day to open it.',
              style: TextStyle(fontSize: 12, color: JudgyColors.muted)),
          if (habits.reminders case final r?)
            Text('Reminders: ${reminderLabel(r.minutes)} (see Settings).',
                style: const TextStyle(fontSize: 12, color: JudgyColors.muted)),
          ReminderWarning(habits: habits),
          const SizedBox(height: 12),
          for (var day = 1; day <= 7; day++)
            Padding(
              // "Is today" is in the key so the new day opens at midnight.
              key: ValueKey((day, day == today)),
              padding: const EdgeInsets.only(bottom: 12),
              child: _DayCard(
                day: day,
                isToday: day == today,
                items: habits.on(day),
                onAdd: () => _edit(context, day),
                onEdit: (h) => _edit(context, day, h),
              ),
            ),
        ],
      ),
    );
  }

  /// Adds an activity to [day], or changes or removes [old].
  Future<void> _edit(BuildContext context, int day, [Habit? old]) async {
    final messenger = ScaffoldMessenger.of(context);
    final result = await showDialog<_HabitEdit>(
      context: context,
      builder: (_) => _HabitDialog(day: day, old: old),
    );
    if (result == null) return;
    final habit = result.habit;
    final saved = await switch ((old, habit)) {
      (null, null) => Future.value(true),
      (null, final h?) => habits.add(h),
      (final o?, null) => habits.remove(o),
      (final o?, final h?) => habits.replace(o, h),
    };
    if (!saved) {
      messenger.showSnackBar(const SnackBar(
          content: Text('Could not save that. Please try again.')));
    }
  }
}

class _DayCard extends StatelessWidget {
  const _DayCard({
    required this.day,
    required this.isToday,
    required this.items,
    required this.onAdd,
    required this.onEdit,
  });
  final int day;
  final bool isToday;
  final List<Habit> items;
  final VoidCallback onAdd;
  final void Function(Habit) onEdit;

  @override
  Widget build(BuildContext context) {
    return JudgyCard(
      padding: EdgeInsets.zero,
      glow: isToday ? null : JudgyColors.muted,
      child: ExpansionTile(
        initiallyExpanded: isToday,
        shape: const Border(),
        collapsedShape: const Border(),
        title: Row(
          children: [
            Flexible(
              child: Text(kWeekdays[day - 1],
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: isToday ? JudgyColors.accent : JudgyColors.ink)),
            ),
            if (isToday) ...[const SizedBox(width: 10), const _TodayTag()],
          ],
        ),
        subtitle: Text(
          switch (items.length) {
            0 => 'Nothing planned',
            1 => '1 activity',
            final n => '$n activities',
          },
          style: const TextStyle(fontSize: 12, color: JudgyColors.muted),
        ),
        childrenPadding: const EdgeInsets.only(bottom: 8),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (items.isEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text('A free day. Add something you want to remember.',
                  style: TextStyle(color: JudgyColors.muted)),
            ),
          for (final h in items)
            ListTile(
              title: Text(h.name),
              leading: SizedBox(
                width: 72,
                child: Text(h.timeLabel,
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: JudgyColors.accent)),
              ),
              trailing: const Icon(Icons.edit_outlined,
                  size: 18, color: JudgyColors.muted, semanticLabel: 'Edit'),
              onTap: () => onEdit(h),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: TextButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add),
              label: const Text('Add activity'),
            ),
          ),
        ],
      ),
    );
  }
}

class _TodayTag extends StatelessWidget {
  const _TodayTag();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: JudgyColors.accent,
        borderRadius: BorderRadius.circular(2),
      ),
      child: const Text('TODAY',
          style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.5,
              color: JudgyColors.ground)),
    );
  }
}

class _LoadFailed extends StatelessWidget {
  const _LoadFailed({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: JudgyCard(
        glow: JudgyColors.coral,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Could not load your habits.',
                style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            const Text('Nothing saved on this phone was changed.',
                style: TextStyle(color: JudgyColors.muted)),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
          ],
        ),
      ),
    );
  }
}

/// What the dialog decided: the new [habit], or null to remove it.
class _HabitEdit {
  const _HabitEdit(this.habit);
  final Habit? habit;
}

/// Asks for one activity's name and time.
class _HabitDialog extends StatefulWidget {
  const _HabitDialog({required this.day, this.old});
  final int day;
  final Habit? old;

  @override
  State<_HabitDialog> createState() => _HabitDialogState();
}

class _HabitDialogState extends State<_HabitDialog> {
  late final _name = TextEditingController(text: widget.old?.name);
  late int? _minutes = widget.old?.minutes;
  String? _nameError;
  String? _timeError;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Habit _habit(int minutes) =>
      Habit(weekday: widget.day, minutes: minutes, name: _name.text.trim());

  Future<void> _pickTime() async {
    final m = _minutes ?? 17 * 60;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _minutes = picked.hour * 60 + picked.minute;
      _timeError = null;
    });
  }

  void _save() {
    final minutes = _minutes;
    setState(() {
      _nameError = _name.text.trim().isEmpty ? 'Enter a name' : null;
      _timeError = minutes == null ? 'Pick a time' : null;
    });
    if (_nameError != null || minutes == null) return;
    Navigator.of(context).pop(_HabitEdit(_habit(minutes)));
  }

  @override
  Widget build(BuildContext context) {
    final minutes = _minutes;
    final day = kWeekdays[widget.day - 1];
    return AlertDialog(
      scrollable: true,
      title: Text(widget.old == null ? 'Add to $day' : 'Edit $day'),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _name,
            autofocus: widget.old == null,
            maxLength: 60,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: 'Activity',
              hintText: 'e.g. Laundry',
              counterText: '',
              errorText: _nameError,
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _pickTime,
            icon: const Icon(Icons.schedule),
            label: Text(
                minutes == null ? 'Pick a time' : _habit(minutes).timeLabel),
          ),
          if (_timeError != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(_timeError!,
                  style:
                      const TextStyle(fontSize: 12, color: JudgyColors.sad)),
            ),
          if (widget.old != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: TextButton.icon(
                style:
                    TextButton.styleFrom(foregroundColor: JudgyColors.coral),
                onPressed: () =>
                    Navigator.of(context).pop(const _HabitEdit(null)),
                icon: const Icon(Icons.delete_outline),
                label: const Text('Remove activity'),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
