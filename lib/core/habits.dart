import 'dart:convert';

/// Full day names, Monday first ([DateTime.weekday] - 1 is the index).
const kWeekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// Something to do every week, e.g. "Chest Day" on Tuesday at 5pm.
class Habit {
  const Habit({
    required this.weekday,
    required this.minutes,
    required this.name,
  })  : assert(weekday >= 1 && weekday <= 7),
        assert(minutes >= 0 && minutes < 24 * 60);

  /// 1 (Monday) to 7 (Sunday), like [DateTime.weekday].
  final int weekday;

  /// Start time in minutes after midnight.
  final int minutes;
  final String name;

  /// "5pm", "7:30pm".
  String get timeLabel {
    final h = minutes ~/ 60;
    final m = minutes % 60;
    final h12 = h % 12 == 0 ? 12 : h % 12;
    final mm = m == 0 ? '' : ':${m.toString().padLeft(2, '0')}';
    return '$h12$mm${h < 12 ? 'am' : 'pm'}';
  }
}

/// The habits on [weekday], earliest first (then by name).
List<Habit> habitsOn(int weekday, Iterable<Habit> all) =>
    all.where((h) => h.weekday == weekday).toList()
      ..sort((a, b) {
        final byTime = a.minutes.compareTo(b.minutes);
        return byTime != 0
            ? byTime
            : a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });

const _version = 1;

/// The text saved on the phone. HabitSchedule.kt reads it too, for reminders.
String encodeHabits(List<Habit> habits) => jsonEncode({
      'version': _version,
      'habits': [
        for (final h in habits)
          {'day': h.weekday, 'minutes': h.minutes, 'name': h.name},
      ],
    });

/// Reads [encodeHabits] text. Throws [FormatException] if any of it is not
/// understood, rather than dropping entries that the next save would erase.
List<Habit> decodeHabits(String text) {
  final data = jsonDecode(text);
  if (data case {'version': _version, 'habits': final List<Object?> items}) {
    return [
      for (final item in items)
        if (item
            case {
              'day': final int day && >= 1 && <= 7,
              'minutes': final int minutes && >= 0 && < 24 * 60,
              'name': final String name,
            })
          Habit(weekday: day, minutes: minutes, name: name)
        else
          throw FormatException('Bad habit', item),
    ];
  }
  throw const FormatException('Unknown habits format');
}
