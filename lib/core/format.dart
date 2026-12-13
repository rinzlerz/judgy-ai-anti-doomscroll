/// "0m", "7m", "1h 05m".
String formatDuration(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60);
  if (h == 0) return '${m}m';
  return '${h}h ${m.toString().padLeft(2, '0')}m';
}

/// "0:42", "12:05" for short live counters.
String formatClock(Duration d) {
  final m = d.inMinutes;
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$m:$s';
}

/// "40s", "6m 40s", "8m", "1h" for mood timing.
String formatSeconds(Duration d) {
  final total = d.inSeconds;
  if (total < 60) return '${total}s';
  if (total % 3600 == 0) return '${total ~/ 3600}h';
  final m = total ~/ 60;
  final s = total % 60;
  return s == 0 ? '${m}m' : '${m}m ${s}s';
}
